import jwt
from datetime import datetime, timedelta
from functools import wraps
from flask import request, jsonify
from ..models.user import User, AuditLog
from . import db

class AuthService:

    @staticmethod
    def generate_token(user_id: int, username: str, role_id: int) -> str:
        payload = {
            'user_id': user_id,
            'username': username,
            'role_id': role_id,
            'exp': datetime.utcnow() + timedelta(hours=24),
            'iat': datetime.utcnow()
        }
        return jwt.encode(payload, 'secret-key', algorithm='HS256')

    @staticmethod
    def verify_token(token: str) -> dict:
        try:
            payload = jwt.decode(token, 'secret-key', algorithms=['HS256'])
            return payload
        except jwt.ExpiredSignatureError:
            return None
        except jwt.InvalidTokenError:
            return None

    @staticmethod
    def authenticate(username: str, password: str) -> User:
        user = User.query.filter_by(username=username).first()
        if user and user.check_password(password):
            return user
        return None

    @staticmethod
    def create_user(username: str, password: str, email: str, role_id: int = 3) -> User:
        user = User(username=username, email=email, role_id=role_id)
        user.set_password(password)
        db.session.add(user)
        db.session.commit()
        return user

    @staticmethod
    def log_audit(user_id: int, action: str, resource_type: str, resource_id: str = None,
                  request_method: str = None, request_path: str = None, ip_address: str = None):
        log = AuditLog(
            user_id=user_id,
            action=action,
            resource_type=resource_type,
            resource_id=resource_id,
            request_method=request_method,
            request_path=request_path,
            ip_address=ip_address
        )
        db.session.add(log)
        db.session.commit()
        return log

    @staticmethod
    def get_audit_logs(page: int = 1, page_size: int = 20, username: str = None):
        query = AuditLog.query
        if username:
            user = User.query.filter_by(username=username).first()
            if user:
                query = query.filter_by(user_id=user.id)

        pagination = query.order_by(AuditLog.created_at.desc()).paginate(
            page=page, per_page=page_size, error_out=False
        )
        return {
            'list': [log.to_dict() for log in pagination.items],
            'total': pagination.total,
            'page': page,
            'page_size': page_size
        }
