"""
Business analysis API module.

This blueprint groups the new portfolio-oriented analysis endpoints under
`/api/v1/analysis` while keeping realtime/offline/admin modules unchanged.
"""
from datetime import datetime, timedelta
from decimal import Decimal

import pymysql
from flask import Blueprint, jsonify, request
from flask_jwt_extended import jwt_required

from config import Config

bp = Blueprint('analysis', __name__)


def get_realtime_db():
    return pymysql.connect(
        host=Config.MYSQL_HOST,
        port=int(Config.MYSQL_PORT),
        user=Config.MYSQL_USER,
        password=Config.MYSQL_PASSWORD,
        database=Config.MYSQL_DB_REALTIME,
        charset='utf8mb4'
    )


def ok(data):
    return jsonify({'code': 200, 'message': 'success', 'data': data}), 200


def fail(message, status=500):
    return jsonify({'code': status, 'message': message, 'data': None}), status


def to_iso(value):
    if value is None:
        return None
    return value.isoformat() if hasattr(value, 'isoformat') else str(value)


def to_number(value):
    if value is None:
        return 0
    if isinstance(value, Decimal):
        return float(value)
    return value


def row_to_camel(row):
    converted = {}
    for key, value in row.items():
        parts = key.split('_')
        camel_key = parts[0] + ''.join(part.capitalize() for part in parts[1:])
        if hasattr(value, 'isoformat'):
            converted[camel_key] = to_iso(value)
        else:
            converted[camel_key] = to_number(value)
    return converted


def parse_date(value, field_name):
    if not value:
        return None
    try:
        return datetime.strptime(value, '%Y-%m-%d').date()
    except ValueError:
        raise ValueError(f'{field_name} must be YYYY-MM-DD')


def resolve_range(default_days=30):
    stat_date = parse_date(request.args.get('statDate'), 'statDate')
    if stat_date:
        return stat_date, stat_date

    end_date = parse_date(request.args.get('endDate'), 'endDate')
    start_date = parse_date(request.args.get('startDate'), 'startDate')

    if not end_date:
        end_date = datetime.now().date()
    if not start_date:
        start_date = end_date - timedelta(days=default_days - 1)
    if start_date > end_date:
        raise ValueError('startDate cannot be later than endDate')

    return start_date, end_date


def latest_stat_date(cursor, table_name, end_date=None):
    if end_date:
        cursor.execute(
            f'SELECT MAX(stat_date) AS stat_date FROM {table_name} WHERE stat_date <= %s',
            (end_date,)
        )
    else:
        cursor.execute(f'SELECT MAX(stat_date) AS stat_date FROM {table_name}')
    row = cursor.fetchone()
    return row.get('stat_date') if row else None


def compare_rate(current, previous):
    current = float(current or 0)
    previous = float(previous or 0)
    if previous == 0:
        return 0
    return round((current - previous) / previous, 4)


def lift_rate(treatment, control):
    treatment = float(treatment or 0)
    control = float(control or 0)
    if control == 0:
        return 0
    return round((treatment - control) / control, 4)


@bp.route('/overview', methods=['GET'])
@jwt_required()
def overview():
    try:
        _, end_date = resolve_range()
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            stat_date = request.args.get('statDate') or latest_stat_date(cursor, 'ads_business_overview', end_date)
            if not stat_date:
                connection.close()
                return ok({'current': None, 'compare': {}})

            cursor.execute(
                """
                SELECT stat_date, gmv, net_gmv, gross_gmv, order_count, pay_user_count,
                       active_user_count, new_user_count, avg_order_value, arpu, arppu,
                       pay_conversion_rate, refund_amount, refund_order_count, refund_rate
                FROM ads_business_overview
                WHERE stat_date = %s
                """,
                (stat_date,)
            )
            current = cursor.fetchone()

            cursor.execute(
                """
                SELECT stat_date, gmv, order_count, pay_user_count, active_user_count,
                       avg_order_value, pay_conversion_rate, refund_rate
                FROM ads_business_overview
                WHERE stat_date < %s
                ORDER BY stat_date DESC
                LIMIT 1
                """,
                (stat_date,)
            )
            previous = cursor.fetchone()

        connection.close()

        current_data = row_to_camel(current) if current else None
        previous_data = row_to_camel(previous) if previous else None
        compare = {}
        if current and previous:
            compare = {
                'gmvMom': compare_rate(current.get('gmv'), previous.get('gmv')),
                'orderCountMom': compare_rate(current.get('order_count'), previous.get('order_count')),
                'payUserCountMom': compare_rate(current.get('pay_user_count'), previous.get('pay_user_count')),
                'activeUserCountMom': compare_rate(current.get('active_user_count'), previous.get('active_user_count')),
                'avgOrderValueMom': compare_rate(current.get('avg_order_value'), previous.get('avg_order_value')),
                'payConversionRateDiff': round(float(current.get('pay_conversion_rate') or 0) - float(previous.get('pay_conversion_rate') or 0), 4),
                'refundRateDiff': round(float(current.get('refund_rate') or 0) - float(previous.get('refund_rate') or 0), 4)
            }

        return ok({'current': current_data, 'previous': previous_data, 'compare': compare})
    except ValueError as exc:
        return fail(str(exc), 400)
    except Exception as exc:
        return fail(f'Failed to fetch analysis overview: {exc}')


@bp.route('/trend', methods=['GET'])
@jwt_required()
def trend():
    try:
        start_date, end_date = resolve_range()
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            cursor.execute(
                """
                SELECT stat_date, gmv, net_gmv, order_count, pay_user_count,
                       active_user_count, avg_order_value, pay_conversion_rate, refund_rate
                FROM ads_business_overview
                WHERE stat_date BETWEEN %s AND %s
                ORDER BY stat_date
                """,
                (start_date, end_date)
            )
            rows = [row_to_camel(row) for row in cursor.fetchall()]
        connection.close()
        return ok(rows)
    except ValueError as exc:
        return fail(str(exc), 400)
    except Exception as exc:
        return fail(f'Failed to fetch analysis trend: {exc}')


@bp.route('/category', methods=['GET'])
@jwt_required()
def category():
    try:
        start_date, end_date = resolve_range()
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            cursor.execute(
                """
                SELECT category_id, MAX(category_name) AS category_name,
                       SUM(pv_count) AS pv_count,
                       SUM(uv_count) AS uv_count,
                       SUM(order_count) AS order_count,
                       SUM(pay_user_count) AS pay_user_count,
                       SUM(sales_count) AS sales_count,
                       SUM(sales_amount) AS sales_amount,
                       SUM(refund_amount) AS refund_amount,
                       SUM(refund_order_count) AS refund_order_count,
                       SUM(sales_amount) / NULLIF(SUM(SUM(sales_amount)) OVER (), 0) AS sales_share,
                       SUM(pay_user_count) / NULLIF(SUM(active_user_count), 0) AS conversion_rate,
                       SUM(refund_order_count) / NULLIF(SUM(order_count), 0) AS refund_rate
                FROM ads_category_analysis
                WHERE stat_date BETWEEN %s AND %s
                GROUP BY category_id
                ORDER BY sales_amount DESC
                LIMIT 50
                """,
                (start_date, end_date)
            )
            rows = [row_to_camel(row) for row in cursor.fetchall()]
        connection.close()
        return ok(rows)
    except ValueError as exc:
        return fail(str(exc), 400)
    except Exception as exc:
        return fail(f'Failed to fetch category analysis: {exc}')


@bp.route('/channel', methods=['GET'])
@jwt_required()
def channel():
    try:
        start_date, end_date = resolve_range()
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            cursor.execute(
                """
                SELECT source_channel,
                       SUM(pv_count) AS pv_count,
                       SUM(uv_count) AS uv_count,
                       SUM(active_user_count) AS active_user_count,
                       SUM(new_user_count) AS new_user_count,
                       SUM(order_count) AS order_count,
                       SUM(pay_user_count) AS pay_user_count,
                       SUM(sales_amount) AS sales_amount,
                       SUM(sales_amount) / NULLIF(SUM(order_count), 0) AS avg_order_value,
                       SUM(pay_user_count) / NULLIF(SUM(active_user_count), 0) AS pay_conversion_rate,
                       AVG(refund_rate) AS refund_rate
                FROM ads_channel_analysis
                WHERE stat_date BETWEEN %s AND %s
                GROUP BY source_channel
                ORDER BY sales_amount DESC
                """,
                (start_date, end_date)
            )
            rows = [row_to_camel(row) for row in cursor.fetchall()]
        connection.close()
        return ok(rows)
    except ValueError as exc:
        return fail(str(exc), 400)
    except Exception as exc:
        return fail(f'Failed to fetch channel analysis: {exc}')


@bp.route('/funnel', methods=['GET'])
@jwt_required()
def funnel():
    try:
        end_date = parse_date(request.args.get('statDate') or request.args.get('endDate'), 'statDate')
        dimension_type = request.args.get('dimensionType', 'overall')
        dimension_value = request.args.get('dimensionValue', 'all')

        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            stat_date = end_date or latest_stat_date(cursor, 'ads_conversion_funnel_analysis')
            if not stat_date:
                connection.close()
                return ok([])

            cursor.execute(
                """
                SELECT stat_date, dimension_type, dimension_value, step_name, step_order,
                       raw_user_count, user_count, previous_step_users, step_conversion_rate,
                       overall_conversion_rate, lost_users, lost_rate
                FROM ads_conversion_funnel_analysis
                WHERE stat_date = %s
                  AND dimension_type = %s
                  AND dimension_value = %s
                ORDER BY step_order
                """,
                (stat_date, dimension_type, dimension_value)
            )
            rows = [row_to_camel(row) for row in cursor.fetchall()]
        connection.close()
        return ok(rows)
    except ValueError as exc:
        return fail(str(exc), 400)
    except Exception as exc:
        return fail(f'Failed to fetch conversion funnel: {exc}')


@bp.route('/user-segments', methods=['GET'])
@jwt_required()
def user_segments():
    try:
        end_date = parse_date(request.args.get('statDate') or request.args.get('endDate'), 'statDate')
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            stat_date = end_date or latest_stat_date(cursor, 'ads_user_segment_summary')
            if not stat_date:
                connection.close()
                return ok([])

            cursor.execute(
                """
                SELECT stat_date, segment_name, segment_value, user_count, user_share,
                       sales_amount, sales_share, avg_order_value, repurchase_rate,
                       operation_suggestion
                FROM ads_user_segment_summary
                WHERE stat_date = %s
                ORDER BY sales_amount DESC, user_count DESC
                """,
                (stat_date,)
            )
            rows = [row_to_camel(row) for row in cursor.fetchall()]
        connection.close()
        return ok(rows)
    except ValueError as exc:
        return fail(str(exc), 400)
    except Exception as exc:
        return fail(f'Failed to fetch user segments: {exc}')


@bp.route('/repurchase', methods=['GET'])
@jwt_required()
def repurchase():
    try:
        end_date = parse_date(request.args.get('statDate') or request.args.get('endDate'), 'statDate')
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            stat_date = end_date or latest_stat_date(cursor, 'ads_repurchase_summary')
            if not stat_date:
                connection.close()
                return ok([])

            cursor.execute(
                """
                SELECT stat_date, window_days, dimension_type, dimension_value,
                       buyer_count, repurchase_user_count, repurchase_rate,
                       avg_purchase_times, avg_repurchase_cycle_days, sales_amount
                FROM ads_repurchase_summary
                WHERE stat_date = %s
                ORDER BY dimension_type, sales_amount DESC
                """,
                (stat_date,)
            )
            rows = [row_to_camel(row) for row in cursor.fetchall()]
        connection.close()
        return ok(rows)
    except ValueError as exc:
        return fail(str(exc), 400)
    except Exception as exc:
        return fail(f'Failed to fetch repurchase analysis: {exc}')


@bp.route('/data-quality', methods=['GET'])
@jwt_required()
def data_quality():
    try:
        end_date = parse_date(request.args.get('statDate') or request.args.get('endDate'), 'statDate')
        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            stat_date = end_date or latest_stat_date(cursor, 'ads_data_quality_report')
            if not stat_date:
                connection.close()
                return ok({'summary': {}, 'rules': []})

            cursor.execute(
                """
                SELECT stat_date, table_name, rule_code, rule_name, total_count,
                       abnormal_count, abnormal_rate, severity, sample_ids, process_strategy
                FROM ads_data_quality_report
                WHERE stat_date = %s
                ORDER BY abnormal_rate DESC, severity DESC
                """,
                (stat_date,)
            )
            rules = [row_to_camel(row) for row in cursor.fetchall()]

        connection.close()
        total_rules = len(rules)
        abnormal_rules = sum(1 for row in rules if row.get('abnormalCount', 0) > 0)
        summary = {
            'statDate': to_iso(stat_date),
            'totalRules': total_rules,
            'abnormalRules': abnormal_rules,
            'passedRules': total_rules - abnormal_rules,
            'maxAbnormalRate': max([row.get('abnormalRate', 0) for row in rules] or [0])
        }
        return ok({'summary': summary, 'rules': rules})
    except ValueError as exc:
        return fail(str(exc), 400)
    except Exception as exc:
        return fail(f'Failed to fetch data quality analysis: {exc}')


@bp.route('/ab-test', methods=['GET'])
@jwt_required()
def ab_test():
    try:
        start_date, end_date = resolve_range()
        experiment_id = request.args.get('experimentId')

        connection = get_realtime_db()
        with connection.cursor(pymysql.cursors.DictCursor) as cursor:
            experiment_params = [start_date, end_date]
            experiment_filter = ''
            if experiment_id:
                experiment_filter = ' AND experiment_id = %s'
                experiment_params.append(experiment_id)

            cursor.execute(
                f"""
                SELECT experiment_id, MAX(experiment_name) AS experiment_name,
                       MIN(stat_date) AS start_date, MAX(stat_date) AS end_date,
                       SUM(sample_users) AS sample_users,
                       SUM(click_users) AS click_users,
                       SUM(order_users) AS order_users,
                       SUM(pay_users) AS pay_users,
                       SUM(pay_amount) AS pay_amount,
                       ROUND(SUM(pay_users) / NULLIF(SUM(sample_users), 0), 4) AS pay_rate,
                       MAX(CASE WHEN group_type = 'treatment' THEN lift_rate ELSE NULL END) AS lift_rate,
                       MAX(conclusion) AS conclusion
                FROM ads_ab_test_result
                WHERE stat_date BETWEEN %s AND %s
                {experiment_filter}
                GROUP BY experiment_id
                ORDER BY end_date DESC, experiment_id
                """,
                tuple(experiment_params)
            )
            experiments = [row_to_camel(row) for row in cursor.fetchall()]

            selected_experiment_id = experiment_id
            if not selected_experiment_id and experiments:
                selected_experiment_id = experiments[0].get('experimentId')

            if not selected_experiment_id:
                connection.close()
                return ok({
                    'experiments': [],
                    'selectedExperimentId': None,
                    'summary': {},
                    'groups': [],
                    'trend': []
                })

            cursor.execute(
                """
                SELECT group_type,
                       SUM(sample_users) AS sample_users,
                       SUM(click_users) AS click_users,
                       SUM(order_users) AS order_users,
                       SUM(pay_users) AS pay_users,
                       SUM(pay_amount) AS pay_amount,
                       ROUND(SUM(click_users) / NULLIF(SUM(sample_users), 0), 4) AS click_rate,
                       ROUND(SUM(order_users) / NULLIF(SUM(sample_users), 0), 4) AS order_rate,
                       ROUND(SUM(pay_users) / NULLIF(SUM(sample_users), 0), 4) AS pay_rate,
                       ROUND(SUM(pay_amount) / NULLIF(SUM(pay_users), 0), 2) AS avg_order_value
                FROM ads_ab_test_result
                WHERE experiment_id = %s
                  AND stat_date BETWEEN %s AND %s
                GROUP BY group_type
                ORDER BY FIELD(group_type, 'control', 'treatment'), group_type
                """,
                (selected_experiment_id, start_date, end_date)
            )
            groups = [row_to_camel(row) for row in cursor.fetchall()]

            cursor.execute(
                """
                SELECT experiment_id, experiment_name, stat_date, group_type,
                       sample_users, click_users, order_users, pay_users, pay_amount,
                       click_rate, order_rate, pay_rate, avg_order_value, lift_rate, conclusion
                FROM ads_ab_test_result
                WHERE experiment_id = %s
                  AND stat_date BETWEEN %s AND %s
                ORDER BY stat_date, FIELD(group_type, 'control', 'treatment'), group_type
                """,
                (selected_experiment_id, start_date, end_date)
            )
            trend = [row_to_camel(row) for row in cursor.fetchall()]

        connection.close()

        control = next((row for row in groups if row.get('groupType') == 'control'), {})
        treatment = next((row for row in groups if row.get('groupType') == 'treatment'), {})
        pay_lift = lift_rate(treatment.get('payRate'), control.get('payRate'))
        click_lift = lift_rate(treatment.get('clickRate'), control.get('clickRate'))
        order_lift = lift_rate(treatment.get('orderRate'), control.get('orderRate'))

        for row in groups:
            if row.get('groupType') == 'control':
                row['liftRate'] = 0
            elif row.get('groupType') == 'treatment':
                row['liftRate'] = pay_lift

        summary = {
            'experimentId': selected_experiment_id,
            'experimentName': trend[0].get('experimentName') if trend else None,
            'startDate': to_iso(start_date),
            'endDate': to_iso(end_date),
            'sampleUsers': sum(float(row.get('sampleUsers') or 0) for row in groups),
            'controlPayRate': control.get('payRate', 0),
            'treatmentPayRate': treatment.get('payRate', 0),
            'payRateLift': pay_lift,
            'clickRateLift': click_lift,
            'orderRateLift': order_lift,
            'payAmountLift': lift_rate(treatment.get('payAmount'), control.get('payAmount')),
            'conclusion': build_ab_conclusion(pay_lift)
        }

        return ok({
            'experiments': experiments,
            'selectedExperimentId': selected_experiment_id,
            'summary': summary,
            'groups': groups,
            'trend': trend
        })
    except ValueError as exc:
        return fail(str(exc), 400)
    except Exception as exc:
        return fail(f'Failed to fetch A/B test analysis: {exc}')


def build_ab_conclusion(pay_lift):
    if pay_lift > 0.02:
        return '实验组支付转化率高于对照组，建议继续扩大样本验证。'
    if pay_lift < -0.02:
        return '实验组支付转化率低于对照组，建议暂停策略并排查原因。'
    return '实验组与对照组差异较小，建议延长实验周期或扩大样本后再判断。'
