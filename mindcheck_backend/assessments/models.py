# mindcheck_backend/assessments/models.py
from django.db import models
from django.conf import settings
from django.utils import timezone 

class Assessment(models.Model):
    name = models.CharField(max_length=100)
    description = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return self.name

class Question(models.Model):
    assessment = models.ForeignKey(Assessment, related_name="questions", on_delete=models.CASCADE)
    text = models.CharField(max_length=255)

    def __str__(self):
        return f"{self.assessment.name}: {self.text[:30]}..."

class UserAssessment(models.Model):
    RISK_CHOICES = [
        ('Low', 'Low'),
        ('Medium', 'Medium'),
        ('High', 'High'),
    ]

    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    assessment = models.ForeignKey(Assessment, on_delete=models.CASCADE)
    total_score = models.IntegerField(default=0)
    notes = models.TextField(blank=True, null=True) 
    risk_level = models.CharField(max_length=10, choices=RISK_CHOICES, default='Low')
    created_at = models.DateTimeField(auto_now_add=True)

    def save(self, *args, **kwargs):
        # FIX: Thresholds now match thesis and Flutter scoring_service.dart
        if self.total_score > 25:
            self.risk_level = 'High'
        elif self.total_score >= 16:
            self.risk_level = 'Medium'
        else:
            self.risk_level = 'Low'
        super().save(*args, **kwargs)

    def __str__(self):
        local_time = timezone.localtime(self.created_at)
        return f"{self.user.username} - {local_time.strftime('%Y-%m-%d %H:%M')}"

class Response(models.Model):
    user_assessment = models.ForeignKey(UserAssessment, related_name="responses", on_delete=models.CASCADE)
    question = models.ForeignKey(Question, on_delete=models.CASCADE)
    answer = models.IntegerField()  # 0-10 scale

    def __str__(self):
        return f"Response to: {self.question.text[:20]}"