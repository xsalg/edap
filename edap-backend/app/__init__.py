from flask import Flask
from flask_sqlalchemy import SQLAlchemy
from flask_jwt_extended import JWTManager
from flask_bcrypt import Bcrypt
from flask_cors import CORS
from config import Config

db = SQLAlchemy()
jwt = JWTManager()
bcrypt = Bcrypt()

def create_app(config_class=Config):
    app = Flask(__name__)
    app.config.from_object(config_class)

    db.init_app(app)
    jwt.init_app(app)
    bcrypt.init_app(app)
    CORS(app)

    from app.api.v1 import auth, realtime, offline, admin, recommendation, analysis
    app.register_blueprint(auth.bp, url_prefix='/api/v1/auth')
    app.register_blueprint(realtime.bp, url_prefix='/api/v1/realtime')
    app.register_blueprint(offline.bp, url_prefix='/api/v1/offline')
    app.register_blueprint(admin.bp, url_prefix='/api/v1/admin')
    app.register_blueprint(recommendation.bp, url_prefix='/api/v1/recommendations')
    app.register_blueprint(analysis.bp, url_prefix='/api/v1/analysis')

    @app.route('/api/v1/health')
    def health_check():
        return {'code': 200, 'message': 'success', 'data': {'status': 'healthy'}}

    return app
