"""
系统管理模块
提供用户管理、角色管理、审计日志查询等管理员接口
"""
from flask import Blueprint, request, jsonify
from flask_jwt_extended import jwt_required, get_jwt_identity
from app import db, bcrypt
from app.models.user import User, Role, AuditLog

bp = Blueprint('admin', __name__)


@bp.route('/users', methods=['GET'])
@jwt_required()
def get_users():
    """
    获取用户列表
    查询参数: page (页码), pageSize (每页数量), keyword (搜索关键词)
    返回分页用户列表
    """
    try:
        page = request.args.get('page', 1, type=int)
        page_size = request.args.get('pageSize', 20, type=int)
        keyword = request.args.get('keyword', '')

        query = User.query

        if keyword:
            query = query.filter(
                (User.username.like(f'%{keyword}%')) |
                (User.email.like(f'%{keyword}%')) |
                (User.real_name.like(f'%{keyword}%'))
            )

        total = query.count()
        users = query.offset((page - 1) * page_size).limit(page_size).all()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': {
                'list': [u.to_dict() for u in users],
                'total': total,
                'page': page,
                'pageSize': page_size
            }
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to get users: {str(e)}',
            'data': None
        }), 500


@bp.route('/users', methods=['POST'])
@jwt_required()
def create_user():
    """
    创建新用户
    仅超级管理员(role_id=1)可执行
    请求体: {"username": "xxx", "password": "xxx", "email": "xxx", "roleId": 3}
    """
    try:
        current_user_id = get_jwt_identity()
        current_user = User.query.get(int(current_user_id))

        if current_user.role_id != 1:
            return jsonify({'code': 403, 'message': 'Only super admin can create users', 'data': None}), 403

        data = request.get_json()

        if not data or not data.get('username') or not data.get('password'):
            return jsonify({'code': 400, 'message': 'Missing required fields', 'data': None}), 400

        if User.query.filter_by(username=data['username']).first():
            return jsonify({'code': 409, 'message': 'Username already exists', 'data': None}), 409

        password_hash = bcrypt.generate_password_hash(data['password']).decode('utf-8')

        new_user = User(
            username=data['username'],
            password_hash=password_hash,
            email=data.get('email', ''),
            real_name=data.get('realName', ''),
            role_id=data.get('roleId', 3),
            status=data.get('status', 1)
        )

        db.session.add(new_user)
        db.session.commit()

        log = AuditLog(
            user_id=current_user.id,
            username=current_user.username,
            action='CREATE_USER',
            resource_type='USER',
            resource_id=new_user.id,
            request_method='POST',
            request_path='/api/v1/admin/users',
            ip_address=request.remote_addr
        )
        db.session.add(log)
        db.session.commit()

        return jsonify({
            'code': 200,
            'message': 'User created successfully',
            'data': new_user.to_dict()
        }), 200

    except Exception as e:
        db.session.rollback()
        return jsonify({
            'code': 500,
            'message': f'Failed to create user: {str(e)}',
            'data': None
        }), 500


@bp.route('/users/<int:user_id>', methods=['PUT'])
@jwt_required()
def update_user(user_id):
    """
    更新用户信息
    超级管理员可更新所有用户，普通用户仅能更新自己
    请求体: {"email": "xxx", "realName": "xxx", "roleId": 3, "status": 1, "password": "xxx"}
    """
    try:
        current_user_id = get_jwt_identity()
        current_user = User.query.get(int(current_user_id))

        if current_user.role_id != 1 and current_user.id != user_id:
            return jsonify({'code': 403, 'message': 'Permission denied', 'data': None}), 403

        user = User.query.get(user_id)
        if not user:
            return jsonify({'code': 404, 'message': 'User not found', 'data': None}), 404

        data = request.get_json()

        if 'email' in data:
            user.email = data['email']
        if 'realName' in data:
            user.real_name = data['realName']
        if 'roleId' in data and current_user.role_id == 1:
            user.role_id = data['roleId']
        if 'status' in data and current_user.role_id == 1:
            user.status = data['status']
        if 'password' in data and data['password']:
            user.password_hash = bcrypt.generate_password_hash(data['password']).decode('utf-8')

        db.session.commit()

        log = AuditLog(
            user_id=current_user.id,
            username=current_user.username,
            action='UPDATE_USER',
            resource_type='USER',
            resource_id=user_id,
            request_method='PUT',
            request_path=f'/api/v1/admin/users/{user_id}',
            ip_address=request.remote_addr
        )
        db.session.add(log)
        db.session.commit()

        return jsonify({
            'code': 200,
            'message': 'User updated successfully',
            'data': user.to_dict()
        }), 200

    except Exception as e:
        db.session.rollback()
        return jsonify({
            'code': 500,
            'message': f'Failed to update user: {str(e)}',
            'data': None
        }), 500


@bp.route('/users/<int:user_id>', methods=['DELETE'])
@jwt_required()
def delete_user(user_id):
    """
    删除用户
    仅超级管理员可执行，不允许删除自己
    """
    try:
        current_user_id = get_jwt_identity()
        current_user = User.query.get(int(current_user_id))

        if current_user.role_id != 1:
            return jsonify({'code': 403, 'message': 'Only super admin can delete users', 'data': None}), 403

        if current_user.id == user_id:
            return jsonify({'code': 400, 'message': 'Cannot delete yourself', 'data': None}), 400

        user = User.query.get(user_id)
        if not user:
            return jsonify({'code': 404, 'message': 'User not found', 'data': None}), 404

        db.session.delete(user)
        db.session.commit()

        log = AuditLog(
            user_id=current_user.id,
            username=current_user.username,
            action='DELETE_USER',
            resource_type='USER',
            resource_id=user_id,
            request_method='DELETE',
            request_path=f'/api/v1/admin/users/{user_id}',
            ip_address=request.remote_addr
        )
        db.session.add(log)
        db.session.commit()

        return jsonify({
            'code': 200,
            'message': 'User deleted successfully',
            'data': None
        }), 200

    except Exception as e:
        db.session.rollback()
        return jsonify({
            'code': 500,
            'message': f'Failed to delete user: {str(e)}',
            'data': None
        }), 500


@bp.route('/roles', methods=['GET'])
@jwt_required()
def get_roles():
    """
    获取角色列表
    返回所有系统角色
    """
    try:
        roles = Role.query.all()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': [r.to_dict() for r in roles]
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to get roles: {str(e)}',
            'data': None
        }), 500


@bp.route('/audit-logs', methods=['GET'])
@jwt_required()
def get_audit_logs():
    """
    获取审计日志列表
    查询参数: page (页码), pageSize (每页数量), username (用户名搜索)
    返回分页审计日志列表
    """
    try:
        page = request.args.get('page', 1, type=int)
        page_size = request.args.get('pageSize', 20, type=int)
        username = request.args.get('username', '')

        query = AuditLog.query

        if username:
            query = query.filter(AuditLog.username.like(f'%{username}%'))

        total = query.count()
        logs = query.order_by(AuditLog.created_at.desc()).offset((page - 1) * page_size).limit(page_size).all()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': {
                'list': [l.to_dict() for l in logs],
                'total': total,
                'page': page,
                'pageSize': page_size
            }
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to get audit logs: {str(e)}',
            'data': None
        }), 500
