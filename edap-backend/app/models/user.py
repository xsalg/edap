from app import db
from datetime import datetime

class User(db.Model):
    __tablename__ = 'sys_user'

    id = db.Column(db.BigInteger, primary_key=True, autoincrement=True)
    username = db.Column(db.String(50), unique=True, nullable=False)
    password_hash = db.Column(db.String(255), nullable=False)
    email = db.Column(db.String(100))
    real_name = db.Column(db.String(50))
    role_id = db.Column(db.Integer, nullable=False)
    status = db.Column(db.SmallInteger, default=1)
    last_login_time = db.Column(db.DateTime)
    last_login_ip = db.Column(db.String(50))
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    def to_dict(self):
        return {
            'id': self.id,
            'username': self.username,
            'email': self.email,
            'realName': self.real_name,
            'roleId': self.role_id,
            'status': self.status,
            'lastLoginTime': self.last_login_time.isoformat() if self.last_login_time else None,
            'lastLoginIp': self.last_login_ip,
            'createdAt': self.created_at.isoformat() if self.created_at else None
        }


class Role(db.Model):
    __tablename__ = 'sys_role'

    id = db.Column(db.Integer, primary_key=True, autoincrement=True)
    role_code = db.Column(db.String(50), unique=True, nullable=False)
    role_name = db.Column(db.String(50), nullable=False)
    permissions = db.Column(db.JSON)
    description = db.Column(db.String(255))
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    def to_dict(self):
        return {
            'id': self.id,
            'roleCode': self.role_code,
            'roleName': self.role_name,
            'permissions': self.permissions,
            'description': self.description
        }


class Permission(db.Model):
    __tablename__ = 'sys_permission'

    id = db.Column(db.Integer, primary_key=True, autoincrement=True)
    perm_key = db.Column(db.String(100), unique=True, nullable=False)
    perm_name = db.Column(db.String(50), nullable=False)
    perm_type = db.Column(db.String(20), default='API')
    resource_path = db.Column(db.String(255))
    description = db.Column(db.String(255))
    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    def to_dict(self):
        return {
            'id': self.id,
            'permKey': self.perm_key,
            'permName': self.perm_name,
            'permType': self.perm_type,
            'resourcePath': self.resource_path,
            'description': self.description
        }


class AuditLog(db.Model):
    __tablename__ = 'sys_audit_log'

    id = db.Column(db.BigInteger, primary_key=True, autoincrement=True)
    user_id = db.Column(db.BigInteger)
    username = db.Column(db.String(50))
    action = db.Column(db.String(50), nullable=False)
    resource_type = db.Column(db.String(50))
    resource_id = db.Column(db.BigInteger)
    request_method = db.Column(db.String(10))
    request_path = db.Column(db.String(255))
    request_params = db.Column(db.Text)
    ip_address = db.Column('request_ip', db.String(50))
    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    def to_dict(self):
        return {
            'id': self.id,
            'userId': self.user_id,
            'username': self.username,
            'action': self.action,
            'resourceType': self.resource_type,
            'resourceId': self.resource_id,
            'requestMethod': self.request_method,
            'requestPath': self.request_path,
            'requestParams': self.request_params,
            'ipAddress': self.ip_address,
            'createdAt': self.created_at.isoformat() if self.created_at else None
        }
