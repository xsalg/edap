import pymysql
from datetime import datetime, timedelta
from typing import List, Dict, Optional
from config import Config

class DataService:

    def __init__(self):
        self.connection_config = {
            'host': Config.MYSQL_HOST,
            'port': int(Config.MYSQL_PORT),
            'user': Config.MYSQL_USER,
            'password': Config.MYSQL_PASSWORD,
            'database': Config.MYSQL_DB_REALTIME,
            'charset': 'utf8mb4'
        }

    def get_connection(self):
        return pymysql.connect(**self.connection_config)

    def get_sales_summary(self, limit: int = 100) -> List[Dict]:
        sql = """
            SELECT window_start, total_amount, total_orders
            FROM real_time_sales_summary
            ORDER BY window_start DESC
            LIMIT %s
        """
        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql, (limit,))
                return cursor.fetchall()

    def get_user_activity(self, limit: int = 100) -> List[Dict]:
        sql = """
            SELECT window_time, active_users, new_users, returning_users
            FROM real_time_user_activity
            ORDER BY window_time DESC
            LIMIT %s
        """
        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql, (limit,))
                return cursor.fetchall()

    def get_category_stats(self) -> Dict:
        sql = """
            SELECT
                pv.category_id,
                pv.category_name,
                SUM(pv.pv_count) AS pv_count,
                COALESCE(SUM(uv.uv_count), 0) AS uv_count
            FROM real_time_category_pv pv
            LEFT JOIN real_time_category_uv uv
              ON pv.category_id = uv.category_id
             AND pv.window_time = uv.window_time
            GROUP BY pv.category_id, pv.category_name
            ORDER BY pv_count DESC
            LIMIT 20
        """
        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql)
                rows = cursor.fetchall()
                return {
                    'pv': [{'categoryName': r['category_name'], 'pvCount': r['pv_count']} for r in rows],
                    'uv': [{'categoryName': r['category_name'], 'uvCount': r['uv_count']} for r in rows]
                }

    def get_hot_products(self, limit: int = 20) -> List[Dict]:
        sql = """
            SELECT product_id, product_name, category_name, sales_count, sales_amount
            FROM real_time_hot_products
            ORDER BY sales_count DESC
            LIMIT %s
        """
        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql, (limit,))
                products = cursor.fetchall()
                for i, p in enumerate(products):
                    p['rankNum'] = i + 1
                return products

    def get_region_sales(self, limit: int = 20) -> List[Dict]:
        sql = """
            SELECT province_code, province_name, sales_amount, order_count
            FROM real_time_region_sales
            ORDER BY sales_amount DESC
            LIMIT %s
        """
        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql, (limit,))
                return cursor.fetchall()

    def get_conversion_funnel(self) -> List[Dict]:
        sql = """
            SELECT step_name, step_order, user_count, conversion_rate
            FROM real_time_conversion_funnel
            ORDER BY step_order
        """
        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql)
                return cursor.fetchall()

    def get_daily_report(self, start_date: str = None, end_date: str = None) -> List[Dict]:
        sql = """
            SELECT stat_date, total_pv, total_uv, bounce_rate, avg_duration_seconds, avg_pages_per_visit
            FROM ads_daily_user_behavior
            WHERE 1=1
        """
        params = []
        if start_date:
            sql += " AND stat_date >= %s"
            params.append(start_date)
        if end_date:
            sql += " AND stat_date <= %s"
            params.append(end_date)
        sql += " ORDER BY stat_date DESC"

        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql, params)
                return cursor.fetchall()

    def get_user_retention(self, stat_date: str = None) -> List[Dict]:
        sql = """
            SELECT stat_date, cohort_date, period_days, cohort_size, retained_users, retention_rate
            FROM ads_user_retention
            WHERE 1=1
        """
        params = []
        if stat_date:
            sql += " AND stat_date = %s"
            params.append(stat_date)
        sql += " ORDER BY cohort_date, period_days"

        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql, params)
                return cursor.fetchall()

    def get_rfm_analysis(self, segment: str = None) -> List[Dict]:
        sql = """
            SELECT user_id, segment_name, recency_days, frequency_count, monetary_amount,
                   r_score, f_score, m_score, rfm_score, segment_value
            FROM ads_rfm_user_segment
            WHERE 1=1
        """
        params = []
        if segment:
            sql += " AND segment_name = %s"
            params.append(segment)
        sql += " ORDER BY rfm_score DESC"

        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql, params)
                return cursor.fetchall()

    def get_product_sales(self, stat_date: str = None) -> List[Dict]:
        sql = """
            SELECT stat_date, product_id, product_name, category_name, sales_count, sales_amount,
                   refund_count, refund_rate
            FROM ads_daily_product_sales
            WHERE 1=1
        """
        params = []
        if stat_date:
            sql += " AND stat_date = %s"
            params.append(stat_date)
        sql += " ORDER BY sales_amount DESC"

        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql, params)
                return cursor.fetchall()

    def get_sales_forecast(self) -> List[Dict]:
        sql = """
            SELECT forecast_date, predicted_amount, predicted_orders, lower_bound, upper_bound
            FROM ads_sales_forecast
            ORDER BY forecast_date
        """
        with self.get_connection() as conn:
            with conn.cursor(pymysql.cursors.DictCursor) as cursor:
                cursor.execute(sql)
                results = cursor.fetchall()
                for r in results:
                    r['forecastDate'] = r.pop('forecast_date')
                    r['predictedAmount'] = r.pop('predicted_amount')
                    r['predictedOrders'] = r.pop('predicted_orders')
                    r['lowerBound'] = r.pop('lower_bound')
                    r['upperBound'] = r.pop('upper_bound')
                return results
