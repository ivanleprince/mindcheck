# mindcheck_backend/assessments/serializers.py
from rest_framework import serializers
from .models import Question, Response, UserAssessment

class QuestionSerializer(serializers.ModelSerializer):
    class Meta:
        model = Question
        fields = ['id', 'text']

class ResponseSerializer(serializers.ModelSerializer):
    class Meta:
        model = Response
        fields = ['question', 'answer']

class UserAssessmentSerializer(serializers.ModelSerializer):
    user = serializers.HiddenField(default=serializers.CurrentUserDefault())
    responses = ResponseSerializer(many=True)

    class Meta:
        model = UserAssessment
        fields = ['id', 'user', 'assessment', 'total_score', 'created_at', 'responses', 'notes', 'risk_level']
        # risk_level is read_only because the backend calculates it
        read_only_fields = ['id', 'total_score', 'created_at', 'risk_level']

    def create(self, validated_data):
        responses_data = validated_data.pop('responses')
        
        user_assessment = UserAssessment.objects.create(**validated_data)

        # Save all responses
        for response_data in responses_data:
            Response.objects.create(user_assessment=user_assessment, **response_data)

        # Calculate total score
        total = sum([r['answer'] for r in responses_data])
        user_assessment.total_score = total

        # FIX: Thresholds now match thesis and Flutter scoring_service.dart
        if total > 25:
            user_assessment.risk_level = "High"
        elif total >= 16:
            user_assessment.risk_level = "Medium"
        else:
            user_assessment.risk_level = "Low"

        user_assessment.save()
        return user_assessment