# Домашнє завдання (lesson-7): Kubernetes (EKS) + ECR + Helm

Проєкт розгортає в AWS (`eu-central-1`):

1. **S3 + DynamoDB**: віддалений бекенд для Terraform state.
2. **VPC**: той самий модуль, що й у lesson-5 (3 публічні та 3 приватні підмережі, IGW, NAT).
3. **ECR**: приватний репозиторій для Docker-образу Django з теми 4.
4. **EKS**: кластер Kubernetes 1.36 у цій VPC, managed node group (2 × `t3.medium`) у приватних підмережах і add-on `metrics-server` для HPA.
5. **Helm-чарт `django-app`**: Deployment, Service (LoadBalancer), HPA (2→6 подів при CPU > 70%) і ConfigMap зі змінними середовища.

## Структура проєкту

```text
lesson-7/
├── main.tf                  # Підключення модулів s3-backend, vpc, ecr, eks
├── backend.tf               # Бекенд S3 + DynamoDB
├── variables.tf             # Регіон і назва кластера
├── outputs.tf               # Виводи (VPC, ECR URL, EKS, команда для kubeconfig)
│
├── modules/
│   ├── s3-backend/          # S3-бакет + DynamoDB для стейту
│   ├── vpc/                 # VPC, підмережі (з тегами для Kubernetes LB), IGW, NAT, маршрути
│   ├── ecr/                 # ECR-репозиторій
│   └── eks/                 # IAM-ролі, EKS-кластер, node group, metrics-server
│
├── charts/
│   └── django-app/
│       ├── Chart.yaml
│       ├── values.yaml      # Образ, сервіс, ресурси, ConfigMap (config:), autoscaling
│       └── templates/
│           ├── _helpers.tpl
│           ├── deployment.yaml  # Образ з ECR + envFrom: configMapRef
│           ├── service.yaml     # type: LoadBalancer
│           ├── configmap.yaml   # Змінні середовища з теми 4
│           ├── hpa.yaml         # autoscaling/v2, CPU 70%, 2..6 реплік
│           └── NOTES.txt
│
└── django/                  # Django-проєкт з теми 4, адаптований під Kubernetes
    ├── Dockerfile           # gunicorn + migrate при старті
    ├── myproject/settings.py  # Налаштування читаються зі змінних середовища
    └── ...
```

## Що змінено в Django порівняно з темою 4

| Було (тема 4)                                  | Стало                                                          | Навіщо                                                                |
| ---------------------------------------------- | -------------------------------------------------------------- | --------------------------------------------------------------------- |
| `ALLOWED_HOSTS` і `DEBUG` прописані в коді     | Беруться з `DJANGO_ALLOWED_HOSTS` і `DJANGO_DEBUG`             | DNS-ім'я LoadBalancer-а наперед невідоме, тож задаємо його через ConfigMap |
| `HOST: "db"` прописаний у коді                 | `POSTGRES_HOST` / `POSTGRES_PORT` зі змінних середовища        | Якщо `POSTGRES_HOST` порожній, застосунок працює на SQLite (окремої БД у кластері немає) |
| `runserver`                                    | `gunicorn` + `migrate` при старті                              | Продакшн-сервер, коректна робота під навантаженням для HPA            |
| Лише `/admin/`                                 | Додано `/`, що повертає JSON з іменем пода                     | Сторінка для перевірки та health-check-ів, видно роботу балансування |

Змінні з `docker-compose.yml` теми 4 (`POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`) перенесено в `values.yaml → config`, з якого Helm генерує ConfigMap.

## Передумови

- AWS CLI v2 з налаштованими обліковими даними (`aws configure` або `aws login`), регіон `eu-central-1`.
- Terraform ≥ 1.5, kubectl, Helm 3, Docker Desktop (запущений).

> ⚠️ **Вартість.** EKS control plane (~$0.10/год), 2 × t3.medium, NAT Gateway та LoadBalancer коштують грошей. Після перевірки обов'язково виконайте розділ «Видалення ресурсів».

## Покрокове розгортання

Усі команди виконуються з каталогу `lesson-7/`.

### Крок 1. Створення S3-бакета для стейту (перший запуск)

Бакета ще немає, тому спочатку працюємо з локальним стейтом:

1. Закоментуйте блок `terraform { backend "s3" { ... } }` у `backend.tf`.
2. Створіть лише бекенд-ресурси:

   ```bash
   terraform init
   terraform apply -target=module.s3_backend
   ```

3. Розкоментуйте `backend.tf` і перенесіть стейт у S3:

   ```bash
   terraform init -migrate-state
   ```

### Крок 2. VPC, ECR та EKS

```bash
terraform plan
terraform apply
```

Створення кластера триває ~10–15 хв. Наприкінці Terraform виведе `ecr_repository_url` і `kubeconfig_command`.

### Крок 3. Доступ до кластера через kubectl

```bash
aws eks update-kubeconfig --region eu-central-1 --name lesson-7-eks
kubectl get nodes
kubectl get pods -n kube-system   # має бути metrics-server
```

### Крок 4. Збірка й завантаження образу в ECR

```bash
cd django
ECR_URL=$(terraform -chdir=.. output -raw ecr_repository_url)
aws ecr get-login-password --region eu-central-1 | docker login --username AWS --password-stdin ${ECR_URL%%/*}
docker build --platform linux/amd64 -t $ECR_URL:latest .
docker push $ECR_URL:latest
cd ..
```

PowerShell:

```powershell
cd django
$ECR_URL = terraform -chdir=.. output -raw ecr_repository_url
# Через cmd /c: Windows PowerShell 5.1 додає до пароля в конвеєрі BOM, і ECR відповідає 400 Bad Request
cmd /c "aws ecr get-login-password --region eu-central-1 | docker login --username AWS --password-stdin $($ECR_URL.Split('/')[0])"
docker build --platform linux/amd64 -t "${ECR_URL}:latest" .
docker push "${ECR_URL}:latest"
cd ..
```

Перевірка: `aws ecr list-images --repository-name lesson-7-django --region eu-central-1`.

### Крок 5. Розгортання Helm-чарта

```bash
helm lint charts/django-app
helm install django charts/django-app --set image.repository=$ECR_URL
```

(Або впишіть URL у `image.repository` у `values.yaml` і запустіть `helm install django charts/django-app`.)

### Крок 6. Перевірка

```bash
kubectl get deploy,pods,svc,hpa,configmap
kubectl get svc django-django-app        # колонка EXTERNAL-IP: DNS-ім'я балансувальника
curl http://<EXTERNAL-IP>/               # {"status": "ok", "pod": "...", "app_env": "eks"}
kubectl exec deploy/django-django-app -- env | grep -E "POSTGRES|DJANGO|APP_ENV"   # змінні з ConfigMap
```

DNS-ім'я LoadBalancer-а починає відповідати через 1–3 хв після створення.

### Крок 7. Перевірка автоскейлінгу (HPA)

В одному терміналі стежте за HPA:

```bash
kubectl get hpa django-django-app -w
```

В іншому створіть навантаження:

```bash
kubectl run load --rm -it --image=busybox --restart=Never -- \
  sh -c "while true; do wget -q -O- http://django-django-app/ >/dev/null; done"
```

Коли CPU перевищить 70%, кількість подів зросте (максимум 6). Після зупинки навантаження (Ctrl+C) HPA приблизно за 5 хв зменшить її назад до 2.

## Видалення ресурсів

Видаляємо у два етапи. Якщо запустити один `terraform destroy`, Terraform знищить S3-бакет зі стейтом раніше, ніж закінчить видаляти решту, і не зможе зберегти стейт.

```bash
# 1. Видаляємо LoadBalancer (інакше VPC не видалиться)
helm uninstall django

# 2. Видаляємо все, крім бекенду
terraform destroy -target=module.eks -target=module.ecr -target=module.vpc

# 3. Повертаємо стейт локально: закоментуйте backend.tf (або перейменуйте його на backend.tf.off)
terraform init -migrate-state

# 4. Видаляємо S3-бакет і DynamoDB
terraform destroy
```

## Результати виконання

Інфраструктуру розгорнуто в регіоні `eu-central-1`, перевірено і після перевірки повністю видалено.

### 1. Terraform: створення інфраструктури

`terraform apply` створив 29 ресурсів: VPC з підмережами, NAT, ECR, EKS-кластер, node group і metrics-server. У виводі є URL ECR-репозиторію, endpoint кластера і команда для налаштування kubectl.

![terraform apply та outputs](./screenshots/terrasoft_apply_outputs.png)

### 2. Кластер Kubernetes (EKS) і доступ через kubectl

- `aws eks update-kubeconfig` додав контекст кластера `lesson-7-eks`.
- Обидва вузли в статусі `Ready`, версія Kubernetes `v1.36`, адреси з приватних підмереж (`10.0.4.x`, `10.0.6.x`).
- У `kube-system` працюють `aws-node`, `coredns`, `kube-proxy` і `metrics-server`.
- `kubectl top nodes` показує метрики, тобто HPA має звідки брати дані.

![kubectl get nodes](./screenshots/kubectl_get_nodes.png)

### 3. ECR з Docker-образом Django

Образ `lesson-7-django:latest` завантажено в ECR (`aws ecr describe-images`).

![ECR образ](./screenshots/Repostories.png)

### 4. Deployment, Service, HPA і ConfigMap, розгорнуті через Helm

`kubectl get deploy,pods,svc,hpa,configmap`:

- **Deployment** `django-django-app`: `2/2` подів `Running`.
- **Service** типу `LoadBalancer` з публічною DNS-адресою ELB.
- **HPA**: `cpu: 1%/70%`, `MINPODS 2`, `MAXPODS 6`.
- **ConfigMap** `django-django-app-config` з 8 змінними.

![Загальний вигляд ресурсів](./screenshots/GeneralView.png)

### 5. ConfigMap зі змінними середовища з теми 4

ConfigMap створений Helm-ом (анотація `meta.helm.sh/release-name: django`) і містить змінні Django та PostgreSQL з `docker-compose.yml` теми 4. До контейнера він підключений через `envFrom`.

![ConfigMap](./screenshots/configMap.png)

### 6. Доступ до застосунку через LoadBalancer

Застосунок відповідає за публічною адресою балансувальника. Значення `app_env: eks` прийшло з ConfigMap.

![Адреса LoadBalancer і відповідь застосунку](./screenshots/LB_address.png)

У браузері різні запити обслуговують різні поди (`...-89twf` і `...-7nx6f`), тобто Service розподіляє трафік між репліками:

![Відповідь застосунку в браузері](./screenshots/result_browser.png)

### 7. Видалення ресурсів

Після перевірки всю інфраструктуру видалено. У регіоні не залишилося EKS-кластерів, NAT Gateway, балансувальників і Elastic IP.

![Усі ресурси видалено](./screenshots/AllDestroyed.png)
