"""
实时数据查询模块
提供实时销售、热销商品、类目统计、用户活动等数据查询接口
"""
from flask import Blueprint, jsonify
from flask_jwt_extended import jwt_required
import pymysql
from config import Config

bp = Blueprint('realtime', __name__)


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


def _sales_summary_item(item):
    total_amount = item.get('total_amount') or 0
    total_orders = item.get('total_orders') or 0
    avg_order_amount = item.get('avg_order_amount')
    if avg_order_amount is None:
        avg_order_amount = round(float(total_amount) / int(total_orders), 2) if int(total_orders or 0) else 0

    return {
        'windowStart': _to_iso(item.get('window_start')),
        'windowEnd': _to_iso(item.get('window_end')),
        'windowDuration': item.get('window_duration'),
        'totalAmount': total_amount,
        'totalOrders': total_orders,
        'avgOrderAmount': avg_order_amount
    }


def _hot_product_item(item):
    return {
        'productId': item.get('product_id'),
        'productName': item.get('product_name'),
        'categoryId': item.get('category_id'),
        'categoryName': item.get('category_name'),
        'salesCount': item.get('sales_count') or 0,
        'salesAmount': item.get('sales_amount') or 0,
        'rankNum': item.get('rank_num'),
        'windowTime': _to_iso(item.get('window_time'))
    }


def _category_pv_item(item):
    return {
        'categoryId': item.get('category_id'),
        'categoryName': item.get('category_name'),
        'pvCount': item.get('pv_count') or 0,
        'windowTime': _to_iso(item.get('window_time'))
    }


def _category_uv_item(item):
    return {
        'categoryId': item.get('category_id'),
        'categoryName': item.get('category_name'),
        'uvCount': item.get('uv_count') or 0,
        'windowTime': _to_iso(item.get('window_time'))
    }


def _user_activity_item(item):
    return {
        'activeUsers': item.get('active_users') or 0,
        'newUsers': item.get('new_users') or 0,
        'returningUsers': item.get('returning_users') or 0,
        'windowTime': _to_iso(item.get('window_time'))
    }


def _conversion_funnel_item(item):
    return {
        'stepName': item.get('step_name'),
        'stepOrder': item.get('step_order'),
        'userCount': item.get('user_count') or 0,
        'conversionRate': item.get('conversion_rate') or 0,
        'windowTime': _to_iso(item.get('window_time'))
    }


def _region_sales_item(item):
    return {
        'provinceCode': item.get('province_code'),
        'provinceName': item.get('province_name'),
        'salesAmount': item.get('sales_amount') or 0,
        'orderCount': item.get('order_count') or 0,
        'windowTime': _to_iso(item.get('window_time'))
    }


def _channel_stats_item(item):
    return {
        'sourceChannel': item.get('source_channel') or '未知渠道',
        'deviceType': item.get('device_type') or '未知设备',
        'pvCount': item.get('pv_count') or 0,
        'uvCount': item.get('uv_count') or 0,
        'eventCount': item.get('event_count') or 0,
        'windowTime': _to_iso(item.get('window_time'))
    }


def _order_status_item(item):
    return {
        'status': item.get('order_status') or 'unknown',
        'statusName': item.get('status_name') or '未知状态',
        'orderCount': item.get('order_count') or 0,
        'salesAmount': item.get('sales_amount') or 0,
        'share': float(item.get('share') or 0),
        'windowStart': _to_iso(item.get('window_start')),
        'windowEnd': _to_iso(item.get('window_end'))
    }


def _payment_method_item(item):
    return {
        'paymentMethod': item.get('payment_method') or '未知方式',
        'orderCount': item.get('order_count') or 0,
        'salesAmount': item.get('sales_amount') or 0,
        'share': float(item.get('share') or 0),
        'windowStart': _to_iso(item.get('window_start')),
        'windowEnd': _to_iso(item.get('window_end'))
    }


def _normalize_conversion_funnel(results):
    normalized = []
    base_users = 0
    previous_users = None

    for item in sorted(results, key=lambda value: (value.get('stepOrder') or 0)):
        actual_users = int(item.get('userCount') or 0)
        if previous_users is None:
            display_users = actual_users
            base_users = actual_users
            conversion_rate = 100.0 if actual_users else 0
        else:
            # Keep the funnel monotonic for presentation when event streams are incomplete.
            display_users = min(actual_users, previous_users)
            conversion_rate = round(display_users * 100.0 / base_users, 2) if base_users else 0

        normalized_item = dict(item)
        normalized_item['rawUserCount'] = actual_users
        normalized_item['userCount'] = display_users
        normalized_item['conversionRate'] = conversion_rate
        normalized.append(normalized_item)
        previous_users = display_users

    return normalized


def _table_has_column(cursor, table_name, column_name):
    cursor.execute(
        """
        SELECT COUNT(*) AS cnt
        FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = %s
          AND COLUMN_NAME = %s
        """,
        (table_name, column_name)
    )
    return (cursor.fetchone() or {}).get('cnt', 0) > 0


def _latest_effective_window(cursor, table_name, time_column, metric_column):
    """
    返回最近一个有业务量的窗口，避免离线回填产生的0值窗口压住实时数据。
    """
    cursor.execute(
        f"""
        SELECT {time_column} AS window_time
        FROM {table_name}
        WHERE {time_column} <= NOW()
        GROUP BY {time_column}
        HAVING COALESCE(SUM({metric_column}), 0) > 0
        ORDER BY {time_column} DESC
        LIMIT 1
        """
    )
    row = cursor.fetchone()
    return row.get('window_time') if row else None


def _latest_sales_window(cursor):
    cursor.execute("SHOW TABLES LIKE 'real_time_sales_summary'")
    if cursor.fetchone() is None:
        return None

    cursor.execute("""
        SELECT window_start, MAX(window_end) AS window_end
        FROM real_time_sales_summary
        WHERE window_start <= NOW()
        GROUP BY window_start
        HAVING COALESCE(SUM(total_orders), 0) > 0 OR COALESCE(SUM(total_amount), 0) > 0
        ORDER BY window_start DESC
        LIMIT 1
    """)
    return cursor.fetchone()


@bp.route('/sales-summary', methods=['GET'])
@jwt_required()
def get_sales_summary():
    """
    获取实时销售汇总数据
    返回最近12个时间窗口的销售统计
    """
    try:
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            latest_window = _latest_sales_window(cursor)
            if latest_window is None:
                connection.close()
                return jsonify({
                    'code': 200,
                    'message': 'success',
                    'data': []
                }), 200

            has_avg_order_amount = _table_has_column(cursor, 'real_time_sales_summary', 'avg_order_amount')
            avg_expr = (
                "MAX(COALESCE(avg_order_amount, ROUND(total_amount / NULLIF(total_orders, 0), 2), 0))"
                if has_avg_order_amount
                else "MAX(COALESCE(ROUND(total_amount / NULLIF(total_orders, 0), 2), 0))"
            )
            sql = f"""
                SELECT window_start,
                       MAX(window_end) AS window_end,
                       MAX(window_duration) AS window_duration,
                       MAX(total_amount) AS total_amount,
                       MAX(total_orders) AS total_orders,
                       {avg_expr} AS avg_order_amount
                FROM real_time_sales_summary
                WHERE window_start BETWEEN DATE_SUB(%s, INTERVAL 55 MINUTE) AND %s
                GROUP BY window_start
                HAVING COALESCE(SUM(total_orders), 0) > 0 OR COALESCE(SUM(total_amount), 0) > 0
                ORDER BY window_start DESC
                LIMIT 12
            """
            cursor.execute(sql, (latest_window['window_start'], latest_window['window_start']))
            rows = cursor.fetchall()
            if not rows:
                fallback_sql = f"""
                    SELECT window_start,
                           MAX(window_end) AS window_end,
                           MAX(window_duration) AS window_duration,
                           MAX(total_amount) AS total_amount,
                           MAX(total_orders) AS total_orders,
                           {avg_expr} AS avg_order_amount
                    FROM real_time_sales_summary
                    WHERE window_start <= %s
                    GROUP BY window_start
                    HAVING COALESCE(SUM(total_orders), 0) > 0 OR COALESCE(SUM(total_amount), 0) > 0
                    ORDER BY window_start DESC
                    LIMIT 12
                """
                cursor.execute(fallback_sql, (latest_window['window_start'],))
                rows = cursor.fetchall()
            results = [_sales_summary_item(item) for item in rows]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch sales summary: {str(e)}',
            'data': None
        }), 500


@bp.route('/hot-products', methods=['GET'])
@jwt_required()
def get_hot_products():
    """
    获取实时热销商品排行
    返回TOP20热销商品
    """
    try:
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            cursor.execute("SHOW TABLES LIKE 'real_time_hot_products'")
            if cursor.fetchone() is None:
                connection.close()
                return jsonify({
                    'code': 200,
                    'message': 'success',
                    'data': []
                }), 200

            latest_window = _latest_effective_window(cursor, 'real_time_hot_products', 'window_time', 'sales_count')
            if latest_window is None:
                connection.close()
                return jsonify({
                    'code': 200,
                    'message': 'success',
                    'data': []
                }), 200

            sql = """
                SELECT product_id, product_name, category_id, category_name,
                       SUM(sales_count) AS sales_count,
                       SUM(sales_amount) AS sales_amount,
                       ROW_NUMBER() OVER (ORDER BY SUM(sales_count) DESC, SUM(sales_amount) DESC) AS rank_num,
                       window_time
                FROM real_time_hot_products
                WHERE window_time = %s
                GROUP BY product_id, product_name, category_id, category_name, window_time
                ORDER BY sales_count DESC, sales_amount DESC
                LIMIT 20
            """
            cursor.execute(sql, (latest_window,))
            results = [_hot_product_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch hot products: {str(e)}',
            'data': None
        }), 500


@bp.route('/category-stats', methods=['GET'])
@jwt_required()
def get_category_stats():
    """
    获取实时类目统计数据
    返回类目PV和UV统计
    """
    try:
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            pv_sql = """
                SELECT category_id, category_name, MAX(pv_count) AS pv_count, window_time
                FROM real_time_category_pv
                WHERE window_time = (
                    SELECT MAX(window_time)
                    FROM real_time_category_pv
                    WHERE window_time <= NOW()
                      AND COALESCE(pv_count, 0) > 0
                )
                GROUP BY category_id, category_name, window_time
                ORDER BY pv_count DESC
                LIMIT 20
            """
            cursor.execute(pv_sql)
            pv_results = [_category_pv_item(item) for item in cursor.fetchall()]

            uv_sql = """
                SELECT category_id, category_name, MAX(uv_count) AS uv_count, window_time
                FROM real_time_category_uv
                WHERE window_time = (
                    SELECT MAX(window_time)
                    FROM real_time_category_uv
                    WHERE window_time <= NOW()
                      AND COALESCE(uv_count, 0) > 0
                )
                GROUP BY category_id, category_name, window_time
                ORDER BY uv_count DESC
                LIMIT 20
            """
            cursor.execute(uv_sql)
            uv_results = [_category_uv_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': {
                'pv': pv_results,
                'uv': uv_results
            }
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch category stats: {str(e)}',
            'data': None
        }), 500


@bp.route('/user-activity', methods=['GET'])
@jwt_required()
def get_user_activity():
    """
    获取实时用户活动数据
    返回活跃用户、新用户、回头客统计
    """
    try:
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            sql = """
                SELECT MAX(active_users) AS active_users,
                       MAX(new_users) AS new_users,
                       MAX(returning_users) AS returning_users,
                       window_time
                FROM real_time_user_activity
                WHERE window_time <= NOW()
                GROUP BY window_time
                HAVING COALESCE(SUM(active_users), 0) > 0
                ORDER BY window_time DESC
                LIMIT 10
            """
            cursor.execute(sql)
            results = [_user_activity_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch user activity: {str(e)}',
            'data': None
        }), 500


@bp.route('/conversion-funnel', methods=['GET'])
@jwt_required()
def get_conversion_funnel():
    """
    获取实时转化漏斗数据
    返回用户行为转化路径统计
    """
    try:
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            latest_window = _latest_effective_window(cursor, 'real_time_conversion_funnel', 'window_time', 'user_count')
            if latest_window is None:
                connection.close()
                return jsonify({
                    'code': 200,
                    'message': 'success',
                    'data': []
                }), 200

            sql = """
                SELECT step_name,
                       step_order,
                       MAX(user_count) AS user_count,
                       MAX(conversion_rate) AS conversion_rate,
                       window_time
                FROM real_time_conversion_funnel
                WHERE window_time = %s
                GROUP BY step_name, step_order, window_time
                ORDER BY step_order ASC
            """
            cursor.execute(sql, (latest_window,))
            results = _normalize_conversion_funnel([
                _conversion_funnel_item(item) for item in cursor.fetchall()
            ])

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch conversion funnel: {str(e)}',
            'data': None
        }), 500


@bp.route('/region-sales', methods=['GET'])
@jwt_required()
def get_region_sales():
    """
    获取实时区域销售数据
    返回各省销售额和订单量统计
    """
    try:
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            latest_window = _latest_effective_window(cursor, 'real_time_region_sales', 'window_time', 'order_count')
            if latest_window is None:
                connection.close()
                return jsonify({
                    'code': 200,
                    'message': 'success',
                    'data': []
                }), 200

            sql = """
                SELECT province_code,
                       province_name,
                       MAX(sales_amount) AS sales_amount,
                       MAX(order_count) AS order_count,
                       window_time
                FROM real_time_region_sales
                WHERE window_time = %s
                GROUP BY province_code, province_name, window_time
                ORDER BY sales_amount DESC
                LIMIT 50
            """
            cursor.execute(sql, (latest_window,))
            results = [_region_sales_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch region sales: {str(e)}',
            'data': None
        }), 500


@bp.route('/channel-stats', methods=['GET'])
@jwt_required()
def get_channel_stats():
    """
    获取实时渠道/设备统计数据
    返回各渠道、各设备类型下的PV、UV和事件量
    """
    try:
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            sql = """
                SELECT source_channel, device_type, pv_count, uv_count, event_count, window_time
                FROM real_time_channel_stats
                WHERE window_time <= NOW()
                ORDER BY window_time DESC, pv_count DESC
                LIMIT 30
            """
            cursor.execute(sql)
            results = [_channel_stats_item(item) for item in cursor.fetchall()]

        connection.close()

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': results
        }), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch channel stats: {str(e)}',
            'data': None
        }), 500


@bp.route('/order-status', methods=['GET'])
@jwt_required()
def get_order_status():
    """
    获取当前有效销售窗口内的订单状态分布。
    """
    try:
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            cursor.execute("SHOW TABLES LIKE 'dwd_order_detail'")
            if cursor.fetchone() is None:
                connection.close()
                return jsonify({'code': 200, 'message': 'success', 'data': []}), 200

            sales_window = _latest_sales_window(cursor)
            if not sales_window:
                connection.close()
                return jsonify({'code': 200, 'message': 'success', 'data': []}), 200

            sql = """
                SELECT status_key AS order_status,
                       CASE status_key
                         WHEN 'paid' THEN '已支付'
                         WHEN 'completed' THEN '已完成'
                         WHEN 'unpaid' THEN '未支付'
                         WHEN 'cancelled' THEN '已取消'
                         WHEN 'refunded' THEN '已退款'
                         ELSE '未知状态'
                       END AS status_name,
                       COUNT(*) AS order_count,
                       COALESCE(SUM(amount), 0) AS sales_amount,
                       ROUND(COUNT(*) * 100 / NULLIF((
                           SELECT COUNT(*)
                           FROM dwd_order_detail
                           WHERE event_time >= %s
                             AND event_time < %s
                       ), 0), 2) AS share,
                       %s AS window_start,
                       %s AS window_end
                FROM (
                    SELECT COALESCE(NULLIF(order_status, ''), NULLIF(status, ''), 'unknown') AS status_key,
                           amount
                    FROM dwd_order_detail
                    WHERE event_time >= %s
                      AND event_time < %s
                ) AS scoped_orders
                GROUP BY status_key
                ORDER BY order_count DESC, sales_amount DESC
            """
            cursor.execute(
                sql,
                (
                    sales_window['window_start'],
                    sales_window['window_end'],
                    sales_window['window_start'],
                    sales_window['window_end'],
                    sales_window['window_start'],
                    sales_window['window_end']
                )
            )
            results = [_order_status_item(item) for item in cursor.fetchall()]

        connection.close()
        return jsonify({'code': 200, 'message': 'success', 'data': results}), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch order status: {str(e)}',
            'data': None
        }), 500


@bp.route('/payment-methods', methods=['GET'])
@jwt_required()
def get_payment_methods():
    """
    获取当前有效销售窗口内的支付方式分布。
    """
    try:
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            cursor.execute("SHOW TABLES LIKE 'dwd_order_detail'")
            if cursor.fetchone() is None:
                connection.close()
                return jsonify({'code': 200, 'message': 'success', 'data': []}), 200

            sales_window = _latest_sales_window(cursor)
            if not sales_window:
                connection.close()
                return jsonify({'code': 200, 'message': 'success', 'data': []}), 200

            sql = """
                SELECT COALESCE(NULLIF(payment_method, ''), '未知方式') AS payment_method,
                       COUNT(*) AS order_count,
                       COALESCE(SUM(amount), 0) AS sales_amount,
                       ROUND(COUNT(*) * 100 / NULLIF((
                           SELECT COUNT(*)
                           FROM dwd_order_detail
                           WHERE event_time >= %s
                             AND event_time < %s
                       ), 0), 2) AS share,
                       %s AS window_start,
                       %s AS window_end
                FROM dwd_order_detail
                WHERE event_time >= %s
                  AND event_time < %s
                GROUP BY payment_method
                ORDER BY order_count DESC, sales_amount DESC
            """
            cursor.execute(
                sql,
                (
                    sales_window['window_start'],
                    sales_window['window_end'],
                    sales_window['window_start'],
                    sales_window['window_end'],
                    sales_window['window_start'],
                    sales_window['window_end']
                )
            )
            results = [_payment_method_item(item) for item in cursor.fetchall()]

        connection.close()
        return jsonify({'code': 200, 'message': 'success', 'data': results}), 200

    except Exception as e:
        return jsonify({
            'code': 500,
            'message': f'Failed to fetch payment methods: {str(e)}',
            'data': None
        }), 500
