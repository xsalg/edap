from datetime import datetime
from typing import Tuple, Optional
import re

def validate_date(date_str: str) -> Tuple[bool, Optional[str]]:
    if not date_str:
        return True, None

    try:
        datetime.strptime(date_str, '%Y-%m-%d')
        return True, None
    except ValueError:
        return False, "Invalid date format. Expected YYYY-MM-DD"

def validate_page_params(page: int, page_size: int) -> Tuple[bool, Optional[str]]:
    if page < 1:
        return False, "Page must be >= 1"
    if page_size < 1 or page_size > 100:
        return False, "Page size must be between 1 and 100"
    return True, None

def validate_email(email: str) -> Tuple[bool, Optional[str]]:
    if not email:
        return False, "Email is required"
    pattern = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
    if not re.match(pattern, email):
        return False, "Invalid email format"
    return True, None

def validate_password(password: str) -> Tuple[bool, Optional[str]]:
    if not password:
        return False, "Password is required"
    if len(password) < 6:
        return False, "Password must be at least 6 characters"
    return True, None

def validate_username(username: str) -> Tuple[bool, Optional[str]]:
    if not username:
        return False, "Username is required"
    if len(username) < 3 or len(username) > 50:
        return False, "Username must be between 3 and 50 characters"
    if not re.match(r'^[a-zA-Z0-9_]+$', username):
        return False, "Username can only contain letters, numbers, and underscores"
    return True, None
