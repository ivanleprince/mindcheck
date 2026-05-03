# mindcheck_backend/assessments/admin.py
from django.contrib import admin
from .models import Assessment, Question, UserAssessment, Response

# To show questions inside the Assessment page
class QuestionInline(admin.TabularInline):
    model = Question
    extra = 1

@admin.register(Assessment)
class AssessmentAdmin(admin.ModelAdmin):
    list_display = ('name', 'created_at')
    inlines = [QuestionInline]

# To show responses inside the UserAssessment page
class ResponseInline(admin.TabularInline):
    model = Response
    extra = 0
    readonly_fields = ('question', 'answer')

@admin.register(UserAssessment)
class UserAssessmentAdmin(admin.ModelAdmin):
    list_display = ('user', 'total_score', 'risk_level', 'created_at')
    list_filter = ('risk_level', 'created_at')
    search_fields = ('user__username', 'notes')
    inlines = [ResponseInline]
    readonly_fields = ('total_score', 'risk_level', 'created_at')

@admin.register(Response)
class ResponseAdmin(admin.ModelAdmin):
    list_display = ('user_assessment', 'question', 'answer')