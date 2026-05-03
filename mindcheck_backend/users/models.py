# mindcheck_backend/users/models.py
from django.contrib.auth.models import AbstractUser
from django.db import models
from django.conf import settings
from datetime import date, timedelta

class User(AbstractUser):
    
    email = models.EmailField(unique=True)

    def __str__(self):
        return self.username

class UserProfile(models.Model):
    user = models.OneToOneField(
        settings.AUTH_USER_MODEL, 
        on_delete=models.CASCADE, 
        related_name='profile'
    )
    streak_count = models.IntegerField(default=0)
    last_checkin_date = models.DateField(null=True, blank=True)

    def update_streak(self):
        today = date.today()
        
        # 1. If it's their first time ever
        if not self.last_checkin_date:
            self.streak_count = 1
        
        # 2. If they already checked in today, do nothing
        elif self.last_checkin_date == today:
            pass 
        
        # 3. If they checked in yesterday, increment streak
        elif self.last_checkin_date == today - timedelta(days=1):
            self.streak_count += 1
        
        # 4. If they missed a day (or more), reset to 1
        else:
            self.streak_count = 1
            
        self.last_checkin_date = today
        self.save()

    def __str__(self):
        return f"{self.user.username}'s Profile - Streak: {self.streak_count}"