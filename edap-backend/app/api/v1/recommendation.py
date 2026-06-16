from flask import Blueprint, request, jsonify
from flask_jwt_extended import jwt_required, get_jwt_identity
import pymysql
import numpy as np
from config import Config

bp = Blueprint('recommendation', __name__)

user_embeddings_cache = {}
product_embeddings_cache = {}


def load_embeddings():
    global user_embeddings_cache, product_embeddings_cache

    try:
        connection = pymysql.connect(
            host=Config.MYSQL_HOST,
            port=int(Config.MYSQL_PORT),
            user=Config.MYSQL_USER,
            password=Config.MYSQL_PASSWORD,
            database=Config.MYSQL_DB_EMBEDDING,
            charset='utf8mb4'
        )

        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            cursor.execute("""
                SELECT item_id AS user_id, embedding
                FROM recommend_embedding
                WHERE item_type = 'user'
            """)
            for row in cursor.fetchall():
                if row['embedding']:
                    user_embeddings_cache[row['user_id']] = parse_embedding(row['embedding'])

            cursor.execute("""
                SELECT item_id AS product_id, embedding
                FROM recommend_embedding
                WHERE item_type = 'product'
            """)
            for row in cursor.fetchall():
                if row['embedding']:
                    product_embeddings_cache[row['product_id']] = parse_embedding(row['embedding'])

        connection.close()
        print(f"Loaded {len(user_embeddings_cache)} user embeddings and {len(product_embeddings_cache)} product embeddings")

    except Exception as e:
        print(f"Failed to load embeddings: {e}")


def parse_embedding(embedding):
    if isinstance(embedding, (list, tuple)):
        return np.array(embedding, dtype=float)
    return np.array([float(x) for x in str(embedding).strip('[]').split(',') if x.strip()], dtype=float)


def cosine_similarity(vec1, vec2):
    if vec1 is None or vec2 is None:
        return 0.0
    dot_product = np.dot(vec1, vec2)
    norm_product = np.linalg.norm(vec1) * np.linalg.norm(vec2)
    if norm_product == 0:
        return 0.0
    return dot_product / norm_product


def get_user_recommendations(user_id, n=20):
    if user_id not in user_embeddings_cache:
        return get_hot_products_fallback(n)

    user_vec = user_embeddings_cache[user_id]
    product_scores = []

    for product_id, product_vec in product_embeddings_cache.items():
        score = cosine_similarity(user_vec, product_vec)
        product_scores.append((product_id, score))

    product_scores.sort(key=lambda x: x[1], reverse=True)
    return product_scores[:n]


def get_hot_products_fallback(n=20):
    try:
        connection = pymysql.connect(
            host=Config.MYSQL_HOST,
            port=int(Config.MYSQL_PORT),
            user=Config.MYSQL_USER,
            password=Config.MYSQL_PASSWORD,
            database=Config.MYSQL_DB_REALTIME,
            charset='utf8mb4'
        )

        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            sql = """
                SELECT product_id, product_name, sales_count, sales_amount
                FROM real_time_hot_products
                ORDER BY sales_count DESC
                LIMIT %s
            """
            cursor.execute(sql, (n,))
            results = cursor.fetchall()

        connection.close()
        return [(r['product_id'], r['sales_count']) for r in results]

    except Exception as e:
        print(f"Failed to get hot products: {e}")
        return []


def get_product_recommendations(product_id, n=10):
    if product_id not in product_embeddings_cache:
        return get_hot_products_fallback(n)

    product_vec = product_embeddings_cache[product_id]
    similar_products = []

    for pid, pvec in product_embeddings_cache.items():
        if pid != product_id:
            score = cosine_similarity(product_vec, pvec)
            similar_products.append((pid, score))

    similar_products.sort(key=lambda x: x[1], reverse=True)
    return similar_products[:n]


load_embeddings()


@bp.route('', methods=['GET'])
@jwt_required()
def get_recommendations():
    try:
        user_id = request.args.get('userId', type=int)
        product_id = request.args.get('productId', type=int)
        n = request.args.get('n', 20, type=int)

        n = min(n, 100)

        if user_id:
            recommendations = get_user_recommendations(user_id, n)
            rec_type = 'personalized'
        elif product_id:
            recommendations = get_product_recommendations(product_id, n)
            rec_type = 'similar'
        else:
            recommendations = get_hot_products_fallback(n)
            rec_type = 'hot'

        product_ids = [r[0] for r in recommendations]

        connection = pymysql.connect(
            host=Config.MYSQL_HOST,
            port=int(Config.MYSQL_PORT),
            user=Config.MYSQL_USER,
            password=Config.MYSQL_PASSWORD,
            database=Config.MYSQL_DB_REALTIME,
            charset='utf8mb4'
        )

        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            if product_ids:
                placeholders = ','.join(['%s'] * len(product_ids))
                sql = f"""
                    SELECT product_id, product_name, category_id, category_name,
                           sales_count, sales_amount
                    FROM real_time_hot_products
                    WHERE product_id IN ({placeholders})
                """
                cursor.execute(sql, tuple(product_ids))
                product_info = {r['product_id']: r for r in cursor.fetchall()}

                results = []
                for pid, score in recommendations:
                    if pid in product_info:
                        info = product_info[pid]
                        info['score'] = float(score)
                        results.append(info)

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': {
                'type': rec_type,
                'recommendations': results
            }
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to get recommendations: {str(e)}',
            'data': None
        }), 500


@bp.route('/feedback', methods=['POST'])
@jwt_required()
def record_feedback():
    try:
        current_user_id = get_jwt_identity()
        data = request.get_json()

        if not data or not data.get('productId') or not data.get('action'):
            return jsonify({'code': 400, 'message': 'Missing required fields', 'data': None}), 400

        product_id = data['productId']
        action = data['action']
        feedback_type = data.get('feedbackType', 'explicit')

        connection = pymysql.connect(
            host=Config.MYSQL_HOST,
            port=int(Config.MYSQL_PORT),
            user=Config.MYSQL_USER,
            password=Config.MYSQL_PASSWORD,
            database=Config.MYSQL_DB_BUSINESS,
            charset='utf8mb4'
        )

        with connection.cursor() as cursor:
            sql = """
                INSERT INTO recommendation_feedback (user_id, product_id, action, score, created_at)
                VALUES (%s, %s, %s, %s, NOW())
            """
            cursor.execute(sql, (current_user_id, product_id, action, data.get('score')))

        connection.commit()
        connection.close()

        return jsonify({
            'code': 200,
            'message': 'Feedback recorded',
            'data': None
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to record feedback: {str(e)}',
            'data': None
        }), 500


@bp.route('/refresh', methods=['POST'])
@jwt_required()
def refresh_embeddings():
    try:
        load_embeddings()

        return jsonify({
            'code': 200,
            'message': 'Embeddings refreshed successfully',
            'data': {
                'userCount': len(user_embeddings_cache),
                'productCount': len(product_embeddings_cache)
            }
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to refresh embeddings: {str(e)}',
            'data': None
        }), 500
