# mindcheck_backend/mindcheck_backend/urls.py
from django.contrib import admin
from django.urls import path, include
from rest_framework.authtoken.views import obtain_auth_token

urlpatterns = [
    path('admin/', admin.site.urls),

    path('api/users/', include('users.urls')),

    # Assessments API
    path('api/assessments/', include('assessments.urls')),

    # Login for API
    path('api/auth/', include('rest_framework.urls')),

    # Token login for mobile app
    path('api/token/', obtain_auth_token),
]
