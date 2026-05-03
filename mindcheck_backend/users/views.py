# mindcheck_backend/users/views.py
import re  # Added for Regex validation
from django.contrib.auth import authenticate
from rest_framework.decorators import api_view, permission_classes
from rest_framework.response import Response
from rest_framework import status
from rest_framework.authtoken.models import Token
from .models import User

# --- VALIDATION HELPERS ---

def is_valid_email(email):
    """
    Checks if the email follows a strict format.
    The {2,4} at the end ensures the domain extension is between 2 and 4 chars.
    This effectively blocks typos like '.commmmm'.
    """
    email_regex = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,4}$'
    return re.match(email_regex, email)

def is_strong_password(password):
    """
    Validates that the password meets security standards:
    - Minimum 8 characters
    - At least one uppercase letter
    - At least one number
    - At least one special character
    """
    if len(password) < 8:
        return False, "Password must be at least 8 characters long."
    if not re.search(r'[A-Z]', password):
        return False, "Password must contain at least one uppercase letter."
    if not re.search(r'[0-9]', password):
        return False, "Password must contain at least one number."
    if not re.search(r'[@$!%*?&#]', password):
        return False, "Password must contain at least one special character (@$!%*?&#)."
    return True, ""

# --- VIEWS ---

@api_view(['POST'])
def register_user(request):
    """
    Handles new user registration with strict email and password validation.
    Normalizes inputs, creates the user, and returns an Auth Token.
    """
    email = request.data.get('email')
    username = request.data.get('username')
    password = request.data.get('password')

    # 1. Check for missing fields
    if not email or not username or not password:
        return Response({'error': 'Email, username, and password are required'}, status=400)

    # Normalize email and username
    email = email.strip().lower()
    username = username.strip().lower()

    # 2. Strict Email Validation
    if not is_valid_email(email):
        return Response({
            'error': 'Invalid email format. Please check for typos (e.g., .commmmm)'
        }, status=400)

    # 3. Strict Password Validation
    is_strong, error_message = is_strong_password(password)
    if not is_strong:
        return Response({'error': error_message}, status=400)

    # 4. Check if Password is too similar to Username
    if password.lower() == username:
        return Response({'error': 'Password is too similar to your username.'}, status=400)

    # 5. Check if user already exists
    if User.objects.filter(email=email).exists():
        return Response({'error': 'Email already exists'}, status=400)
    if User.objects.filter(username=username).exists():
        return Response({'error': 'Username already exists'}, status=400)

    # 6. Create user (Triggers signals for UserProfile)
    user = User.objects.create_user(email=email, username=username, password=password)
    
    # 7. Create Auth Token immediately
    token, created = Token.objects.get_or_create(user=user)
    
    return Response({
        'message': 'User registered successfully',
        'token': token.key,
        'user_id': user.id,
        'username': user.username,
        'streak': 0 
    }, status=status.HTTP_201_CREATED)


@api_view(['POST'])
def login_user(request):
    """
    Authenticates user via email or username and returns a security Token.
    """
    username_or_email = request.data.get('username') or request.data.get('email')
    password = request.data.get('password')

    if not username_or_email or not password:
        return Response({'error': 'Username/email and password are required'}, status=400)

    # Handle Email Login: Convert email to username for authenticate()
    if "@" in username_or_email:
        try:
            user_obj = User.objects.get(email=username_or_email.lower())
            username_or_email = user_obj.username
        except User.DoesNotExist:
            return Response({'error': 'Invalid username/email or password'}, status=400)

    # Authenticate the user
    user = authenticate(request, username=username_or_email, password=password)

    if user is not None:
        # Get or create the Auth Token
        token, created = Token.objects.get_or_create(user=user)
        
        return Response({
            'message': 'Login successful',
            'token': token.key,
            'user_id': user.id,
            'username': user.username,
            'streak': user.profile.streak_count if hasattr(user, 'profile') else 0
        })
    
    return Response({'error': 'Invalid username/email or password'}, status=400)