"""
用户认证模块
提供用户注册、登录、Token刷新、密码修改等功能
"""
from flask import Blueprint, request, jsonify
from flask_jwt_extended import create_access_token, create_refresh_token, jwt_required, get_jwt_identity
from app import db, bcrypt
from app.models.user import User, AuditLog
from datetime import datetime

bp = Blueprint('auth', __name__)


@bp.route('/register', methods=['POST'])
def register():
    """
    用户注册接口
    请求体: {"username": "xxx", "password": "xxx", "email": "xxx", "realName": "xxx"}
    """
    data = request.get_json()

    if not data or not data.get('username') or not data.get('password'):
        return jsonify({'code': 400, 'message': 'Missing username or password', 'data': None}), 400

    username = data['username']
    password = data['password']
    email = data.get('email', '')
    real_name = data.get('realName', '')

    if User.query.filter_by(username=username).first():
        return jsonify({'code': 409, 'message': 'Username already exists', 'data': None}), 409

    password_hash = bcrypt.generate_password_hash(password).decode('utf-8')

    new_user = User(
        username=username,
        password_hash=password_hash,
        email=email,
        real_name=real_name,
        role_id=3
    )

    db.session.add(new_user)
    db.session.commit()

    log = AuditLog(
        user_id=new_user.id,
        username=new_user.username,
        action='REGISTER',
        resource_type='USER',
        resource_id=new_user.id,
        request_method='POST',
        request_path='/api/v1/auth/register',
        ip_address=request.remote_addr
    )
    db.session.add(log)
    db.session.commit()

    return jsonify({
        'code': 200,
        'message': 'Registration successful',
        'data': new_user.to_dict()
    }), 200


@bp.route('/login', methods=['POST'])
def login():
    """
    用户登录接口
    请求体: {"username": "xxx", "password": "xxx"}
    返回: {"accessToken": "xxx", "refreshToken": "xxx", "user": {...}}
    """
    data = request.get_json()

    if not data or not data.get('username') or not data.get('password'):
        return jsonify({'code': 400, 'message': 'Missing username or password', 'data': None}), 400

    username = data['username']
    password = data['password']

    user = User.query.filter_by(username=username).first()

    if not user or not bcrypt.check_password_hash(user.password_hash, password):
        return jsonify({'code': 401, 'message': 'Invalid username or password', 'data': None}), 401

    if user.status != 1:
        return jsonify({'code': 403, 'message': 'User account is disabled', 'data': None}), 403

    user.last_login_time = datetime.utcnow()
    user.last_login_ip = request.remote_addr
    db.session.commit()

    access_token = create_access_token(identity=str(user.id))
    refresh_token = create_refresh_token(identity=str(user.id))

    log = AuditLog(
        user_id=user.id,
        username=user.username,
        action='LOGIN',
        resource_type='USER',
        resource_id=user.id,
        request_method='POST',
        request_path='/api/v1/auth/login',
        ip_address=request.remote_addr
    )
    db.session.add(log)
    db.session.commit()

    return jsonify({
        'code': 200,
        'message': 'Login successful',
        'data': {
            'accessToken': access_token,
            'refreshToken': refresh_token,
            'user': user.to_dict()
        }
    }), 200


@bp.route('/refresh', methods=['POST'])
@jwt_required(refresh=True)
def refresh():
    """
    刷新访问令牌接口
    需要携带有效的refreshToken
    """
    current_user_id = get_jwt_identity()
    access_token = create_access_token(identity=current_user_id)

    return jsonify({
        'code': 200,
        'message': 'Token refreshed',
        'data': {'accessToken': access_token}
    }), 200


@bp.route('/me', methods=['GET'])
@jwt_required()
def get_current_user():
    """
    获取当前登录用户信息接口
    需要携带有效的accessToken
    """
    current_user_id = get_jwt_identity()
    user = User.query.get(int(current_user_id))

    if not user:
        return jsonify({'code': 404, 'message': 'User not found', 'data': None}), 404

    return jsonify({
        'code': 200,
        'message': 'success',
        'data': user.to_dict()
    }), 200


@bp.route('/change-password', methods=['POST'])
@jwt_required()
def change_password():
    """
    修改密码接口
    请求体: {"oldPassword": "xxx", "newPassword": "xxx"}
    """
    current_user_id = get_jwt_identity()
    user = User.query.get(int(current_user_id))
    data = request.get_json()

    if not data or not data.get('oldPassword') or not data.get('newPassword'):
        return jsonify({'code': 400, 'message': 'Missing password fields', 'data': None}), 400

    if not bcrypt.check_password_hash(user.password_hash, data['oldPassword']):
        return jsonify({'code': 401, 'message': 'Invalid old password', 'data': None}), 401

    user.password_hash = bcrypt.generate_password_hash(data['newPassword']).decode('utf-8')
    db.session.commit()

    return jsonify({
        'code': 200,
        'message': 'Password changed successfully',
        'data': None
    }), 200
