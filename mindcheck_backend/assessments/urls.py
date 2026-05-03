# mindcheck_backend/assessments/urls.py
from django.urls import path
from .views import get_questions, submit_assessment, get_assessments, export_pdf_report, analyze_text

urlpatterns = [
    path('questions/', get_questions, name='get_questions'),
    path('submit/', submit_assessment, name='submit_assessment'),
    path('analyze-text/', analyze_text, name='analyze_text'),
    path('history/', get_assessments, name='get_assessments'),
    path('export-pdf-report/', export_pdf_report, name='export_pdf'),
]