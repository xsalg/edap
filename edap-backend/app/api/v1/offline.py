"""
离线报表数据查询模块
提供日报、用户留存、RFM分析、商品销售、销售预测等离线报表查询接口
"""
from flask import Blueprint, request, jsonify
from flask_jwt_extended import jwt_required
import pymysql
import re
from datetime import date
from config import Config

bp = Blueprint('offline', __name__)
SAFE_IDENTIFIER_RE = re.compile(r'^[A-Za-z_][A-Za-z0-9_]*$')


def get_realtime_db():
    """
    创建实时数据库连接
    """
    return pymysql.connect(
        host=Config.MYSQL_HOST,
        port=int(Config.MYSQL_PORT),
        user=Config.MYSQL_USER,
        password=Config.MYSQL_PASSWORD,
        database=Config.MYSQL_DB_REALTIME,
        charset='utf8mb4'
    )


def _to_iso(value):
    if value is None:
        return None
    return value.isoformat() if hasattr(value, 'isoformat') else str(value)


def _daily_report_item(item):
    return {
        'statDate': _to_iso(item.get('stat_date')),
        'totalPv': item.get('total_pv') or 0,
        'totalUv': item.get('total_uv') or 0,
        'bounceRate': item.get('bounce_rate') or 0,
        'avgDurationSeconds': item.get('avg_duration_seconds') or 0,
        'avgPagesPerVisit': item.get('avg_pages_per_visit') or 0
    }


def _user_retention_item(item):
    return {
        'statDate': _to_iso(item.get('stat_date')),
        'cohortDate': _to_iso(item.get('cohort_date')),
        'periodDays': item.get('period_days') or 0,
        'cohortSize': item.get('cohort_size') or 0,
        'retainedUsers': item.get('retained_users') or 0,
        'retentionRate': item.get('retention_rate') or 0
    }


def _rfm_item(item):
    return {
        'statDate': _to_iso(item.get('stat_date')),
        'userId': item.get('user_id'),
        'recencyDays': item.get('recency_days') or 0,
        'frequencyCount': item.get('frequency_count') or 0,
        'monetaryAmount': item.get('monetary_amount') or 0,
        'rScore': item.get('r_score') or 0,
        'fScore': item.get('f_score') or 0,
        'mScore': item.get('m_score') or 0,
        'rfmScore': item.get('rfm_score') or 0,
        'segmentName': item.get('segment_name'),
        'segmentValue': item.get('segment_value')
    }


def _product_sales_item(item):
    return {
        'statDate': _to_iso(item.get('stat_date')),
        'productId': item.get('product_id'),
        'productName': item.get('product_name'),
        'categoryId': item.get('category_id'),
        'categoryName': item.get('category_name'),
        'salesCount': item.get('sales_count') or 0,
        'salesAmount': item.get('sales_amount') or 0,
        'refundCount': item.get('refund_count') or 0,
        'refundRate': item.get('refund_rate') or 0
    }


def _sales_forecast_item(item):
    return {
        'forecastDate': _to_iso(item.get('forecast_date')),
        'predictedAmount': item.get('predicted_amount') or 0,
        'predictedOrders': item.get('predicted_orders') or 0,
        'lowerBound': item.get('lower_bound') or 0,
        'upperBound': item.get('upper_bound') or 0
    }


@bp.route('/daily-report', methods=['GET'])
@jwt_required()
def get_daily_report():
    """
    获取日报数据
    查询参数: statDate 或 startDate/endDate (可选，格式YYYY-MM-DD)
    返回用户行为日报统计
    """
    try:
        stat_date = request.args.get('statDate')
        start_date = request.args.get('startDate')
        end_date = request.args.get('endDate')

        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            if start_date and end_date:
                sql = """
                    SELECT stat_date, total_pv, total_uv, bounce_rate,
                           avg_duration_seconds, avg_pages_per_visit
                    FROM ads_daily_user_behavior
                    WHERE stat_date BETWEEN %s AND %s
                    ORDER BY stat_date DESC
                """
                cursor.execute(sql, (start_date, end_date))
            elif stat_date:
                sql = """
                    SELECT stat_date, total_pv, total_uv, bounce_rate,
                           avg_duration_seconds, avg_pages_per_visit
                    FROM ads_daily_user_behavior
                    WHERE stat_date = %s
                """
                cursor.execute(sql, (stat_date,))
            else:
                sql = """
                    SELECT stat_date, total_pv, total_uv, bounce_rate,
                           avg_duration_seconds, avg_pages_per_visit
                    FROM ads_daily_user_behavior
                    ORDER BY stat_date DESC
                    LIMIT 30
                """
                cursor.execute(sql)

            results = [_daily_report_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch daily report: {str(e)}',
            'data': None
        }), 500


@bp.route('/user-retention', methods=['GET'])
@jwt_required()
def get_user_retention():
    """
    获取用户留存数据
    查询参数: statDate (可选)
    返回用户留存率统计数据
    """
    try:
        stat_date = request.args.get('statDate')

        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            if stat_date:
                sql = """
                    SELECT stat_date, cohort_date, period_days, cohort_size,
                           retained_users, retention_rate
                    FROM ads_user_retention
                    WHERE stat_date = %s
                    ORDER BY period_days
                """
                cursor.execute(sql, (stat_date,))
            else:
                sql = """
                    SELECT stat_date, cohort_date, period_days, cohort_size,
                           retained_users, retention_rate
                    FROM ads_user_retention
                    ORDER BY stat_date DESC, period_days
                    LIMIT 100
                """
                cursor.execute(sql)

            results = [_user_retention_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch user retention: {str(e)}',
            'data': None
        }), 500


@bp.route('/rfm-analysis', methods=['GET'])
@jwt_required()
def get_rfm_analysis():
    """
    获取RFM用户分群数据
    查询参数: statDate (可选), segment (可选，高价值用户/活跃用户等)
    返回用户RFM评分和分群结果
    """
    try:
        stat_date = request.args.get('statDate')
        segment = request.args.get('segment')

        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            sql = """
                SELECT stat_date, user_id, recency_days, frequency_count,
                       monetary_amount, r_score, f_score, m_score,
                       rfm_score, segment_name, segment_value
                FROM ads_rfm_user_segment
                WHERE 1=1
            """
            params = []

            if stat_date:
                sql += " AND stat_date = %s"
                params.append(stat_date)
            else:
                sql += """
                    AND stat_date = COALESCE(
                        (SELECT MAX(stat_date) FROM ads_rfm_user_segment WHERE stat_date <= CURDATE()),
                        (SELECT MAX(stat_date) FROM ads_rfm_user_segment)
                    )
                """

            if segment:
                sql += " AND segment_name = %s"
                params.append(segment)

            sql += " ORDER BY stat_date DESC, rfm_score DESC LIMIT 100"
            cursor.execute(sql, params)

            results = [_rfm_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch RFM analysis: {str(e)}',
            'data': None
        }), 500


@bp.route('/product-sales', methods=['GET'])
@jwt_required()
def get_product_sales():
    """
    获取商品销售数据
    查询参数: statDate (可选), categoryId (可选), limit (默认100，最大500)
    返回商品销售排行和退款统计
    """
    try:
        stat_date = request.args.get('statDate')
        category_id = request.args.get('categoryId')
        limit = request.args.get('limit', 100, type=int)

        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            sql = """
                SELECT stat_date, product_id, product_name, category_id,
                       category_name, sales_count, sales_amount, refund_count, refund_rate
                FROM ads_daily_product_sales
                WHERE 1=1
            """
            params = []

            if stat_date:
                sql += " AND stat_date = %s"
                params.append(stat_date)

            if category_id:
                sql += " AND category_id = %s"
                params.append(int(category_id))

            sql += " ORDER BY sales_amount DESC LIMIT %s"
            params.append(min(limit, 500))

            cursor.execute(sql, params)
            results = [_product_sales_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch product sales: {str(e)}',
            'data': None
        }), 500


@bp.route('/sales-forecast', methods=['GET'])
@jwt_required()
def get_sales_forecast():
    """
    获取销售预测数据
    返回未来7天的销售预测和置信区间
    """
    try:
        start_date = request.args.get('startDate') or date.today().isoformat()
        limit = request.args.get('limit', 7, type=int)

        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            sql = """
                SELECT forecast_date,
                       MAX(predicted_amount) AS predicted_amount,
                       MAX(predicted_orders) AS predicted_orders,
                       MAX(lower_bound) AS lower_bound,
                       MAX(upper_bound) AS upper_bound
                FROM ads_sales_forecast
                WHERE forecast_date >= %s
                GROUP BY forecast_date
                ORDER BY forecast_date ASC
                LIMIT %s
            """
            cursor.execute(sql, (start_date, max(1, min(limit, 30))))
            results = [_sales_forecast_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch sales forecast: {str(e)}',
            'data': None
        }), 500


@bp.route('/query/condition', methods=['POST'])
@jwt_required()
def condition_query():
    """
    通用条件查询接口
    请求体: {"table": "表名", "conditions": {}, "page": 1, "pageSize": 20}
    仅支持预定义的允许查询表
    """
    try:
        data = request.get_json()

        if not data or not data.get('table'):
            return jsonify({'code': 400, 'message': 'Missing table name', 'data': None}), 400

        table = data.get('table')
        conditions = data.get('conditions', {})
        page = max(int(data.get('page', 1)), 1)
        page_size = min(max(int(data.get('pageSize', 20)), 1), 100)

        allowed_tables = [
            'ads_daily_user_behavior', 'ads_daily_product_sales',
            'ads_user_retention', 'ads_rfm_user_segment', 'ads_sales_forecast',
            'real_time_sales_summary', 'real_time_hot_products',
            'real_time_category_pv', 'real_time_category_uv'
        ]

        if table not in allowed_tables:
            return jsonify({'code': 403, 'message': 'Table not allowed', 'data': None}), 403

        for key in conditions.keys():
            if not SAFE_IDENTIFIER_RE.match(key):
                return jsonify({'code': 400, 'message': f'Invalid condition field: {key}', 'data': None}), 400

        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            where_clauses = []
            params = []

            for key, value in conditions.items():
                where_clauses.append(f"{key} = %s")
                params.append(value)

            where_sql = " AND ".join(where_clauses) if where_clauses else "1=1"

            count_sql = f"SELECT COUNT(*) as total FROM {table} WHERE {where_sql}"
            cursor.execute(count_sql, params)
            total = cursor.fetchone()['total']

            offset = (page - 1) * page_size
            query_sql = f"SELECT * FROM {table} WHERE {where_sql} LIMIT %s OFFSET %s"
            params.extend([page_size, offset])

            cursor.execute(query_sql, params)
            results = cursor.fetchall()

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': {
                'list': results,
                'total': total,
                'page': page,
                'pageSize': page_size
            }
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to execute query: {str(e)}',
            'data': None
        }), 500
