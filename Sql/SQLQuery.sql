--Q1
SELECT  
    DATEFROMPARTS(YEAR(ws.created_at), MONTH(ws.created_at), 1) AS year_month,  
    COUNT(DISTINCT ws.website_session_id) AS total_sessions,  
    COUNT(DISTINCT o.order_id) AS total_orders,  
    ROUND(COUNT(DISTINCT o.order_id) * 100.0  
        / COUNT(DISTINCT ws.website_session_id), 2) AS conversion_rate_pct  
FROM website_sessions ws  
LEFT JOIN orders o ON ws.website_session_id = o.website_session_id  
WHERE ws.created_at >= '2012-03-19' AND ws.created_at < '2013-03-19'  
GROUP BY DATEFROMPARTS(YEAR(ws.created_at), MONTH(ws.created_at), 1)  
ORDER BY year_month;
--Q2
SELECT
    DATEFROMPARTS(YEAR(ws.created_at), MONTH(ws.created_at), 1) AS year_month,
    CASE
        WHEN ws.utm_source IS NOT NULL THEN ws.utm_source + ' - ' + ISNULL(ws.utm_campaign, 'n/a')
        WHEN ws.utm_source IS NULL AND ws.http_referer IS NOT NULL THEN 'organic_search'
        ELSE 'direct'
    END AS channel_source,
    COUNT(DISTINCT ws.website_session_id) AS sessions,
    ROUND(COUNT(DISTINCT ws.website_session_id) * 100.0
        / SUM(COUNT(DISTINCT ws.website_session_id)) OVER (
            PARTITION BY DATEFROMPARTS(YEAR(ws.created_at), MONTH(ws.created_at), 1)
          ), 2) AS pct_of_month
FROM website_sessions ws
WHERE ws.created_at >= '2012-03-19' AND ws.created_at < '2013-03-19'  
GROUP BY
    DATEFROMPARTS(YEAR(ws.created_at), MONTH(ws.created_at), 1),
    CASE
        WHEN ws.utm_source IS NOT NULL THEN ws.utm_source + ' - ' + ISNULL(ws.utm_campaign, 'n/a')
        WHEN ws.utm_source IS NULL AND ws.http_referer IS NOT NULL THEN 'organic_search'
        ELSE 'direct'
    END
ORDER BY year_month, sessions DESC;
--Q3
SELECT
    CASE
        WHEN ws.utm_source IS NOT NULL THEN ws.utm_source + ' - ' + ISNULL(ws.utm_campaign, 'n/a')
        WHEN ws.utm_source IS NULL AND ws.http_referer IS NOT NULL THEN 'organic_search'
        ELSE 'direct'
	END AS channel_source,  
    COUNT(DISTINCT ws.website_session_id) AS total_sessions,  
    COUNT(DISTINCT o.order_id) AS total_orders,  
    ROUND(COUNT(DISTINCT o.order_id) * 100.0  
        / COUNT(DISTINCT ws.website_session_id), 2) AS conversion_rate_pct  
FROM website_sessions ws  
LEFT JOIN orders o ON ws.website_session_id = o.website_session_id  
WHERE ws.created_at >= '2012-03-19' AND ws.created_at < '2013-03-19'  
GROUP BY
	CASE
        WHEN ws.utm_source IS NOT NULL THEN ws.utm_source + ' - ' + ISNULL(ws.utm_campaign, 'n/a')
        WHEN ws.utm_source IS NULL AND ws.http_referer IS NOT NULL THEN 'organic_search'
        ELSE 'direct'
    END 
ORDER BY total_sessions DESC;
--Q4
-- session's first pageview within the test window, restricted to  
-- gsearch nonbrand, landing page = /home or /lander-1  
WITH session_first_pv AS (
    SELECT ws.website_session_id,
           MIN(wp.website_pageview_id) AS first_pageview_id
    FROM website_sessions ws
    JOIN website_pageviews wp ON ws.website_session_id = wp.website_session_id
    WHERE ws.utm_source = 'gsearch' AND ws.utm_campaign = 'nonbrand'
      AND ws.created_at >= '2012-06-19' AND ws.created_at <= '2013-03-10'
    GROUP BY ws.website_session_id
),
session_landing_page AS (
    SELECT sfp.website_session_id, wp.pageview_url AS landing_page
    FROM session_first_pv sfp
    JOIN website_pageviews wp ON sfp.first_pageview_id = wp.website_pageview_id
    WHERE wp.pageview_url IN ('/home', '/lander-1')
)
SELECT
    slp.landing_page,
    COUNT(DISTINCT slp.website_session_id) AS sessions,
    COUNT(DISTINCT o.order_id)             AS orders,
    ROUND(COUNT(DISTINCT o.order_id) * 100.0
        / COUNT(DISTINCT slp.website_session_id), 2) AS cvr_pct
FROM session_landing_page slp
LEFT JOIN orders o ON slp.website_session_id = o.website_session_id
GROUP BY slp.landing_page;
--Q5
SELECT  
    wp.pageview_url AS billing_version,  
    COUNT(DISTINCT wp.website_session_id) AS sessions,  
    ROUND(SUM(ISNULL(o.price_usd,0)) / COUNT(DISTINCT wp.website_session_id), 2)  
        AS revenue_per_session  
FROM website_pageviews wp  
LEFT JOIN orders o ON wp.website_session_id = o.website_session_id  
WHERE wp.created_at BETWEEN '2012-09-10' AND '2013-01-05'  
  AND wp.pageview_url IN ('/billing','/billing-2')  
GROUP BY wp.pageview_url;
--Q6
SELECT
    CASE
        WHEN o.created_at < '2013-01-06' THEN 'pre-launch'
        ELSE 'post-launch'
    END AS period,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(AVG(CAST(o.items_purchased AS FLOAT)), 2) AS avg_items_per_order,
    ROUND(SUM(o.price_usd) * 1.0 / COUNT(DISTINCT o.order_id), 2) AS aov
FROM orders o
WHERE o.created_at >= DATEADD(DAY, -30, '2013-01-06')
  AND o.created_at < DATEADD(DAY, 30, '2013-01-06')
GROUP BY
    CASE
        WHEN o.created_at < '2013-01-06' THEN 'pre-launch'
        ELSE 'post-launch'
    END;
--Q7
--Remove existing temporary table to avoid duplication errors
IF OBJECT_ID('tempdb..#funnel_flags') IS NOT NULL DROP TABLE #funnel_flags;
--Identify whether each session reached key funnel steps from landing page to purchase completion
SELECT
    ws.website_session_id,
    wp_land.pageview_url AS landing_page,
    MAX(CASE WHEN wp.pageview_url = '/products' THEN 1 ELSE 0 END)             AS product_made_it,
    MAX(CASE WHEN wp.pageview_url = '/cart' THEN 1 ELSE 0 END)                 AS cart_made_it,
    MAX(CASE WHEN wp.pageview_url = '/shipping' THEN 1 ELSE 0 END)             AS shipping_made_it,
    MAX(CASE WHEN wp.pageview_url IN ('/billing','/billing-2') THEN 1 ELSE 0 END) AS billing_made_it,
    MAX(CASE WHEN wp.pageview_url = '/thank-you-for-your-order' THEN 1 ELSE 0 END) AS thankyou_made_it
INTO #funnel_flags
FROM website_sessions ws
JOIN (
    SELECT website_session_id, MIN(website_pageview_id) AS first_pv_id
    FROM website_pageviews GROUP BY website_session_id
) fpv ON ws.website_session_id = fpv.website_session_id
JOIN website_pageviews wp_land ON fpv.first_pv_id = wp_land.website_pageview_id
JOIN website_pageviews wp ON ws.website_session_id = wp.website_session_id
WHERE ws.utm_source = 'gsearch' AND ws.utm_campaign = 'nonbrand'
  AND ws.created_at >= '2012-06-19' AND ws.created_at <= '2013-03-10'
  AND wp_land.pageview_url IN ('/home', '/lander-1')
GROUP BY ws.website_session_id, wp_land.pageview_url;
-- Compare user drop-off rates across different funnel stages
SELECT
    landing_page,
    COUNT(DISTINCT website_session_id) AS sessions,
    ROUND(SUM(product_made_it)  * 100.0 / COUNT(DISTINCT website_session_id), 2) AS products_click_rt,
    ROUND(SUM(cart_made_it)     * 100.0 / COUNT(DISTINCT website_session_id), 2) AS cart_click_rt,
    ROUND(SUM(shipping_made_it) * 100.0 / COUNT(DISTINCT website_session_id), 2) AS shipping_click_rt,
    ROUND(SUM(billing_made_it)  * 100.0 / COUNT(DISTINCT website_session_id), 2) AS billing_click_rt,
    ROUND(SUM(thankyou_made_it) * 100.0 / COUNT(DISTINCT website_session_id), 2) AS thankyou_click_rt
FROM #funnel_flags
GROUP BY landing_page;