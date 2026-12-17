---
nl: 各支付方式的订单占比、金额占比和平均分期数
sql: |
  SELECT primary_payment_type, order_count, order_share, payment_amount, amount_share, avg_installments
  FROM "ads_payment_mix"
  ORDER BY order_count DESC
---
