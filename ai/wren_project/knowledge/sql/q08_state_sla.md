---
nl: 各州订单数、超时率和差评率，按订单数从高到低
sql: |
  SELECT customer_state, order_count, avg_delivery_days, avg_promised_days, late_rate, bad_review_rate
  FROM "ads_delivery_sla_state"
  ORDER BY order_count DESC
---
