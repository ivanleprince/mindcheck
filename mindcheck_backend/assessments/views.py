# mindcheck_backend/assessments/views.py
import io
from datetime import datetime
from django.http import HttpResponse
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response as DRFResponse
from rest_framework import status

from reportlab.lib.pagesizes import letter
from reportlab.lib import colors
from reportlab.lib.units import inch
from reportlab.platypus import SimpleDocTemplate, Table, TableStyle, Paragraph, Spacer
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle

from .models import Question, UserAssessment, Response as ModelResponse, Assessment
from .serializers import QuestionSerializer, UserAssessmentSerializer
from .nlp_engine import analyze_answers

# --- SENTIMENT LOGIC ---
def analyze_notes(notes):
    if not notes:
        return "No notes provided. Try journaling next time to track your triggers!"

    notes_lower = notes.lower()

    risk_keywords = [
        'urge', 'craving', 'drink', 'bottle', 'alcohol', 'smoke', 'joint', 'weed',
        'high', 'temptation', 'slip', 'relapse', 'triggered', 'bar', 'party',
        'beer', 'liquor', 'drug', 'using', 'pills', 'vodka', 'wine', 'whiskey'
    ]
    anxiety_keywords = [
        'stress', 'worried', 'anxious', 'panic', 'scared', 'nervous', 'overwhelmed',
        'racing', 'heart', 'shaky', 'tension', 'afraid', 'restless', 'uneasy',
        'pressure', 'deadline', 'work', 'fearing', 'scary', 'jittery'
    ]
    depression_keywords = [
        'sad', 'lonely', 'crying', 'empty', 'hopeless', 'tired', 'exhausted',
        'useless', 'worthless', 'dark', 'heavy', 'miserable', 'down', 'unmotivated',
        'give up', 'failure', 'alone', 'hurt', 'depressed', 'gloomy'
    ]
    anger_keywords = [
        'angry', 'mad', 'furious', 'annoyed', 'pissed', 'hate', 'irritated',
        'frustrated', 'yelling', 'argument', 'fight', 'screaming', 'bitter'
    ]
    positive_keywords = [
        'happy', 'calm', 'good', 'better', 'relaxed', 'proud', 'excited',
        'peaceful', 'strong', 'sober', 'clear', 'grateful', 'joy', 'success',
        'victory', 'stable', 'smiling', 'optimistic', 'hopeful', 'content'
    ]

    if any(word in notes_lower for word in risk_keywords):
        return "Heads up: We noticed some high-risk keywords. Remember your 'Why' and reach out to your support system if the urge grows."
    if any(word in notes_lower for word in anxiety_keywords):
        return "You seem to be carrying some tension. Have you tried a 4-7-8 breathing exercise today?"
    if any(word in notes_lower for word in depression_keywords):
        return "It sounds like things are heavy right now. Be gentle with yourself today; small steps still count as progress."
    if any(word in notes_lower for word in anger_keywords):
        return "We sense some frustration. Try to step away for a moment and take five deep breaths before reacting."
    if any(word in notes_lower for word in positive_keywords):
        return "Fantastic energy! Acknowledge this win — you're doing the hard work and it's paying off."

    return "Thank you for journaling. Keeping a record of your thoughts is a powerful step in your journey!"


# --- VIEWS ---

@api_view(['GET'])
def get_questions(request):
    questions = Question.objects.all()
    serializer = QuestionSerializer(questions, many=True)
    return DRFResponse(serializer.data)


@api_view(['POST'])
@permission_classes([IsAuthenticated])
def submit_assessment(request):
    data = request.data
    try:
        assessment_category = Assessment.objects.first()
        if not assessment_category:
            assessment_category = Assessment.objects.create(name="Daily Check-in")

        user_assessment = UserAssessment.objects.create(
            user=request.user,
            assessment=assessment_category,
            total_score=data.get('total_score', 0),
            notes=data.get('notes', '')
        )

        responses_data = data.get('responses', [])
        for item in responses_data:
            try:
                question = Question.objects.get(id=item['question'])
                ModelResponse.objects.create(
                    user_assessment=user_assessment,
                    question=question,
                    answer=item['answer']
                )
            except (Question.DoesNotExist, KeyError):
                continue

        # FIX: Specific exception instead of bare except
        try:
            user_profile = request.user.profile
            user_profile.update_streak()
            streak = user_profile.streak_count
        except Exception:
            streak = 0

        insight = analyze_notes(user_assessment.notes)

        return DRFResponse({
            "message": "Assessment submitted successfully",
            "total_score": user_assessment.total_score,
            "risk_level": user_assessment.risk_level,
            "current_streak": streak,
            "sentiment_insight": insight
        }, status=status.HTTP_201_CREATED)

    except Exception as e:
        return DRFResponse({"error": str(e)}, status=status.HTTP_400_BAD_REQUEST)


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def get_assessments(request):
    assessments = UserAssessment.objects.filter(user=request.user).order_by('-created_at')
    serializer = UserAssessmentSerializer(assessments, many=True)
    return DRFResponse(serializer.data)


@api_view(['POST'])
@permission_classes([IsAuthenticated])
def analyze_text(request):
    """
    Accept free-text answers, run NLP, save the assessment, and return insights.

    Request body:
    {
        "answers": {"Question text": "User free-text answer", ...},
        "notes": "optional journal entry",
        "question_ids": {"Question text": question_id_int, ...}
    }
    """
    data = request.data
    answers = data.get("answers", {})
    notes = data.get("notes", "")
    question_ids = data.get("question_ids", {})

    if not answers:
        return DRFResponse({"error": "No answers provided"}, status=status.HTTP_400_BAD_REQUEST)

    result = analyze_answers(answers)

    try:
        assessment_category = Assessment.objects.first()
        if not assessment_category:
            assessment_category = Assessment.objects.create(name="Daily Check-in")

        # Build a concise note that captures all text answers
        answer_summary = " | ".join(
            f"{q[:40]}: {a[:60]}" for q, a in answers.items() if a.strip()
        )
        combined_notes = (f"{notes}\n\n{answer_summary}").strip() if notes else answer_summary

        user_assessment = UserAssessment.objects.create(
            user=request.user,
            assessment=assessment_category,
            total_score=int(result.total_score),
            notes=combined_notes,
        )
        # Override the auto-calculated risk_level with NLP band
        UserAssessment.objects.filter(pk=user_assessment.pk).update(risk_level=result.band)

        # Link responses to questions (normalised 0-10 proxy score)
        proxy_answer = max(0, min(10, int(result.total_score / 10)))
        for q_text, q_id in question_ids.items():
            try:
                question = Question.objects.get(id=int(q_id))
                ModelResponse.objects.create(
                    user_assessment=user_assessment,
                    question=question,
                    answer=proxy_answer,
                )
            except (Question.DoesNotExist, ValueError):
                continue

        try:
            request.user.profile.update_streak()
            streak = request.user.profile.streak_count
        except Exception:
            streak = 0

        return DRFResponse({
            "message": "Assessment analysed and saved",
            "assessment_id": user_assessment.id,
            "score": result.total_score,
            "risk_band": result.band,
            "confidence": result.confidence,
            "flagged_keywords": result.flagged_keywords,
            "sentiment": result.sentiment,
            "emotion": result.emotion,
            "analysis_message": result.message,
            "tip": result.tip,
            "has_crisis_flag": result.has_crisis_flag,
            "current_streak": streak,
        }, status=status.HTTP_201_CREATED)

    except Exception as e:
        return DRFResponse({"error": str(e)}, status=status.HTTP_400_BAD_REQUEST)


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def export_pdf_report(request):
    assessments = UserAssessment.objects.filter(user=request.user).order_by('-created_at')[:20]

    buffer = io.BytesIO()
    doc = SimpleDocTemplate(buffer, pagesize=letter)
    elements = []
    styles = getSampleStyleSheet()

    title_style = ParagraphStyle(
        'TitleStyle', parent=styles['Heading1'],
        textColor=colors.HexColor("#1A237E"), fontSize=22, spaceAfter=20
    )

    elements.append(Paragraph("MindCheck Progress Report", title_style))
    elements.append(Paragraph(f"<b>User:</b> {request.user.username}", styles['Normal']))
    elements.append(Paragraph(f"<b>Generated:</b> {datetime.now().strftime('%Y-%m-%d %H:%M')}", styles['Normal']))
    elements.append(Spacer(1, 0.3 * inch))

    data = [["Date", "Score", "Risk Level", "Notes"]]
    for a in assessments:
        date_str = a.created_at.strftime("%Y-%m-%d")
        clean_note = (a.notes[:35] + '...') if a.notes and len(a.notes) > 35 else (a.notes or "N/A")
        data.append([date_str, str(a.total_score), a.risk_level, clean_note])

    table = Table(data, colWidths=[1.2*inch, 0.8*inch, 1.2*inch, 3.3*inch])
    table.setStyle(TableStyle([
        ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor("#2196F3")),
        ('TEXTCOLOR', (0, 0), (-1, 0), colors.whitesmoke),
        ('ALIGN', (0, 0), (-1, -1), 'CENTER'),
        ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
        ('FONTSIZE', (0, 0), (-1, 0), 12),
        ('BOTTOMPADDING', (0, 0), (-1, 0), 12),
        ('BACKGROUND', (0, 1), (-1, -1), colors.HexColor("#F0F7FF")),
        ('GRID', (0, 0), (-1, -1), 1, colors.grey),
        ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
        ('TEXTCOLOR', (2, 1), (2, -1), colors.black),
    ]))
    elements.append(table)

    elements.append(Spacer(1, 0.5 * inch))
    footer_style = ParagraphStyle('FooterStyle', parent=styles['Italic'], alignment=1, textColor=colors.grey)
    elements.append(Paragraph("Keep going — every check-in is a step toward mental clarity.", footer_style))

    doc.build(elements)

    pdf = buffer.getvalue()
    buffer.close()

    response = HttpResponse(pdf, content_type='application/pdf')
    response['Content-Disposition'] = f'attachment; filename="{request.user.username}_report.pdf"'
    return response