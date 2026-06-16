import pymysql
import math
from typing import List, Dict, Tuple, Optional
from config import Config

class RecommendationService:

    def __init__(self):
        self.connection_config = {
            'host': Config.MYSQL_HOST,
            'port': int(Config.MYSQL_PORT),
            'user': Config.MYSQL_USER,
            'password': Config.MYSQL_PASSWORD,
            'database': Config.MYSQL_DB_EMBEDDING,
            'charset': 'utf8mb4'
        }
        self.user_embeddings_cache = {}
        self.product_embeddings_cache = {}
        self.load_embeddings()

    def get_connection(self):
        return pymysql.connect(**self.connection_config)

    def load_embeddings(self):
        try:
            with self.get_connection() as conn:
                with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                    cursor.execute("""
                        SELECT item_id AS user_id, embedding AS user_embedding
                        FROM recommend_embedding
                        WHERE item_type = 'user'
                    """)
                    for row in cursor.fetchall():
                        if row['user_embedding']:
                            self.user_embeddings_cache[row['user_id']] = self._parse_vector(row['user_embedding'])

                    cursor.execute("""
                        SELECT item_id AS product_id, embedding AS product_embedding
                        FROM recommend_embedding
                        WHERE item_type = 'product'
                    """)
                    for row in cursor.fetchall():
                        if row['product_embedding']:
                            self.product_embeddings_cache[row['product_id']] = self._parse_vector(row['product_embedding'])
        except Exception as e:
            print(f"Failed to load embeddings: {e}")

    def _parse_vector(self, vector_str: str) -> List[float]:
        if not vector_str:
            return []
        if isinstance(vector_str, str):
            return [float(x) for x in vector_str.strip('[]').split(',') if x.strip()]
        return vector_str

    def cosine_similarity(self, vec1: List[float], vec2: List[float]) -> float:
        if not vec1 or not vec2 or len(vec1) != len(vec2):
            return 0.0
        dot_product = sum(a * b for a, b in zip(vec1, vec2))
        norm1 = math.sqrt(sum(a * a for a in vec1))
        norm2 = math.sqrt(sum(b * b for b in vec2))
        if norm1 == 0 or norm2 == 0:
            return 0.0
        return dot_product / (norm1 * norm2)

    def get_user_recommendations(self, user_id: int, n: int = 20) -> List[Tuple[int, float]]:
        if user_id not in self.user_embeddings_cache:
            return self.get_hot_products_fallback(n)

        user_vec = self.user_embeddings_cache[user_id]
        product_scores = []

        for product_id, product_vec in self.product_embeddings_cache.items():
            score = self.cosine_similarity(user_vec, product_vec)
            product_scores.append((product_id, score))

        product_scores.sort(key=lambda x: x[1], reverse=True)
        return product_scores[:n]

    def get_product_recommendations(self, product_id: int, n: int = 20) -> List[Tuple[int, float]]:
        if product_id not in self.product_embeddings_cache:
            return self.get_hot_products_fallback(n)

        product_vec = self.product_embeddings_cache[product_id]
        similar_scores = []

        for other_product_id, other_vec in self.product_embeddings_cache.items():
            if other_product_id == product_id:
                continue
            score = self.cosine_similarity(product_vec, other_vec)
            similar_scores.append((other_product_id, score))

        similar_scores.sort(key=lambda x: x[1], reverse=True)
        return similar_scores[:n]

    def get_hot_products_fallback(self, n: int = 20) -> List[Tuple[int, float]]:
        sql = """
            SELECT product_id, sales_count
            FROM real_time_hot_products
            ORDER BY sales_count DESC
            LIMIT %s
        """
        try:
            with pymysql.connect(
                host=Config.MYSQL_HOST,
                port=int(Config.MYSQL_PORT),
                user=Config.MYSQL_USER,
                password=Config.MYSQL_PASSWORD,
                database=Config.MYSQL_DB_REALTIME,
                charset='utf8mb4'
            ) as conn:
                with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                    cursor.execute(sql, (n,))
                    results = cursor.fetchall()
                    return [(r['product_id'], float(r['sales_count'])) for r in results]
        except:
            return []

    def get_recommendations_with_details(self, user_id: int, n: int = 20) -> List[Dict]:
        recommendations = self.get_user_recommendations(user_id, n)

        if not recommendations:
            return []

        product_ids = [r[0] for r in recommendations]
        scores = [r[1] for r in recommendations]

        placeholders = ','.join(['%s'] * len(product_ids))
        sql = f"""
            SELECT product_id, product_name, category_name, sales_amount, sales_count
            FROM real_time_hot_products
            WHERE product_id IN ({placeholders})
        """

        with pymysql.connect(
            host=Config.MYSQL_HOST,
            port=int(Config.MYSQL_PORT),
            user=Config.MYSQL_USER,
            password=Config.MYSQL_PASSWORD,
            database=Config.MYSQL_DB_REALTIME,
            charset='utf8mb4'
        ) as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql, product_ids)
                products = {p['product_id']: p for p in cursor.fetchall()}

                result = []
                for product_id, score in zip(product_ids, scores):
                    if product_id in products:
                        item = products[product_id]
                        item['similarityScore'] = round(score, 4)
                        result.append(item)
                return result
