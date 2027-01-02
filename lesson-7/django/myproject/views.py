import os
import socket

from django.http import JsonResponse


def index(request):
    """Проста сторінка: показує, який под обробив запит (зручно дивитись на HPA)."""
    return JsonResponse(
        {
            "status": "ok",
            "message": "Django is running on Amazon EKS",
            "pod": socket.gethostname(),
            "app_env": os.environ.get("APP_ENV", "local"),
        }
    )
