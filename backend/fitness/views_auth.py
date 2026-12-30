from django.contrib.auth import authenticate
from django.contrib.auth.models import User
from django.db import IntegrityError
from rest_framework import serializers, status
from .authentication import DeviceAuthentication, issue_session
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import DailyActivity, FitnessGoal, Meal, Workout
from .serializers import UserSerializer


class RegisterSerializer(serializers.Serializer):
    username = serializers.CharField(
        max_length=150,
        error_messages={'blank': 'Enter a username.'},
    )
    email = serializers.EmailField(
        required=False,
        allow_blank=True,
        error_messages={'invalid': 'Enter a valid email address or leave it blank.'},
    )
    password = serializers.CharField(
        min_length=8,
        write_only=True,
        error_messages={
            'blank': 'Enter a password.',
            'min_length': 'Use at least 8 characters for your password.',
        },
    )
    first_name = serializers.CharField(required=False, allow_blank=True, max_length=150)
    last_name = serializers.CharField(required=False, allow_blank=True, max_length=150)

    def validate_username(self, value):
        username = value.strip()
        if not username:
            raise serializers.ValidationError('Enter a username.')
        return username


class LoginSerializer(serializers.Serializer):
    username = serializers.CharField()
    password = serializers.CharField(write_only=True)


class AuthResponseMixin:
    def auth_response(self, user, status_code=status.HTTP_200_OK):
        token = self.request.headers['Authorization'].split()[1] if self.request.auth else issue_session(user)
        return Response(
            {
                'token': token,
                'user': UserSerializer(user).data,
                'counts': {
                    'workouts': Workout.objects.filter(user=user).count(),
                    'meals': Meal.objects.filter(user=user).count(),
                    'goals': FitnessGoal.objects.filter(user=user).count(),
                    'daily_activities': DailyActivity.objects.filter(user=user).count(),
                },
            },
            status=status_code,
        )


class RegisterView(AuthResponseMixin, APIView):
    permission_classes = [AllowAny]
    authentication_classes = []

    def post(self, request):
        serializer = RegisterSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        try:
            user = User.objects.create_user(
                username=data['username'].strip(),
                email=data.get('email', '').strip(),
                password=data['password'],
                first_name=data.get('first_name', '').strip(),
                last_name=data.get('last_name', '').strip(),
            )
        except IntegrityError:
            return Response({'detail': 'Username is already taken.'}, status=status.HTTP_400_BAD_REQUEST)

        return self.auth_response(user, status.HTTP_201_CREATED)


class LoginView(AuthResponseMixin, APIView):
    permission_classes = [AllowAny]
    authentication_classes = []

    def post(self, request):
        serializer = LoginSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = authenticate(
            request,
            username=serializer.validated_data['username'],
            password=serializer.validated_data['password'],
        )
        if user is None:
            return Response({'detail': 'Invalid username or password.'}, status=status.HTTP_400_BAD_REQUEST)
        if not user.is_active:
            return Response({'detail': 'Account is disabled.'}, status=status.HTTP_403_FORBIDDEN)
        return self.auth_response(user)


class MeView(AuthResponseMixin, APIView):
    authentication_classes = [DeviceAuthentication]
    permission_classes = [IsAuthenticated]

    def get(self, request):
        return self.auth_response(request.user)

    def delete(self, request):
        from django.db import transaction
        password = request.data.get('password')
        if not isinstance(password, str) or not password or not request.user.check_password(password):
            return Response({'detail': 'Check your password.'}, status=status.HTTP_400_BAD_REQUEST)
        with transaction.atomic():
            request.user.delete()
        return Response({'message': 'Account deleted.'})


class LogoutView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        if request.auth is not None:
            request.auth.delete()
        else:
            from django.contrib.auth import logout
            logout(request._request)
        return Response({'message': 'Logged out.'})
