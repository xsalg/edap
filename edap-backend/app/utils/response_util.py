from flask import jsonify
from typing import Any, Optional

def success_response(data: Any = None, message: str = "Success", code: int = 200):
    return jsonify({
        'code': code,
        'message': message,
        'data': data
    }), code

def error_response(message: str = "Error", code: int = 400, errors: Optional[dict] = None):
    response = {
        'code': code,
        'message': message
    }
    if errors:
        response['errors'] = errors
    return jsonify(response), code

def paginated_response(items: list, total: int, page: int, page_size: int, message: str = "Success"):
    return jsonify({
        'code': 200,
        'message': message,
        'data': {
            'list': items,
            'total': total,
            'page': page,
            'page_size': page_size
        }
    })
