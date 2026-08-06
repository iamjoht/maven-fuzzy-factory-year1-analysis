<img width="1536" height="1024" alt="Image" src="https://github.com/user-attachments/assets/ccb7d031-72a5-4baf-8dd5-4cab994b8f8f" />

# Year 1 Website Performance & A/B Test Analysis
*Prepared for: Head of Marketing*

*Analysis period: March 19, 2012 - March 19, 2013 (Company Year 1)*

*Tooling: Microsoft SQL Server (T-SQL) for data extraction, Python (matplotlib) for visualization*
___

# 1\. Project Background
Maven Fuzzy Factory is an online retailer of children's toys. The company launched its first product in March 2012 and has since expanded to a small catalog of plush toys sold primarily through paid search.
The Head of Marketing has requested a review of the company's first year of operation ahead of a board meeting. The goal is to tell the growth story using trended performance data, and to quantify the impact of two live experiments the team ran during the year: a landing page test (/home vs /lander-1) and a billing page test (/billing vs /billing-2).
## 1\.1 The database
The analysis is based on the Maven Fuzzy Factory sample database provided by Maven Analytics Data Playground, a simulated e-commerce dataset designed for SQL and business analytics practice. Dataset source: https://mavenanalytics.io/data-playground/toy-store-e-commerce-database The database models the end-to-end customer journey, from website visits to completed orders and refunds. It consists of six related tables connected through primary and foreign key relationships. The ERD below illustrates the database schema used throughout this project.
<img width="1536" height="1024" alt="Image" src="https://github.com/user-attachments/assets/156de4f4-77df-485c-95b1-30912bef90b7" />
### Database Overview

| Table                  | Description                                                                                                                |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| **website_sessions**   | Stores one record for each website session, including traffic source, marketing campaign, device type and visit timestamp. |
| **website_pageviews**  | Contains every page viewed within a session and is used to reconstruct landing pages and customer conversion funnels.      |
| **orders**             | Records completed purchases, including revenue, product information and cost of goods sold.                                |
| **products**           | Product dimension table containing the product catalog.                                                                    |
| **order_items**        | Stores line-item level purchase details for each order.                                                                    |
| **order_item_refunds** | Records refunded order items and refund amounts.                                                                           |

The primary analytical workflow follows the customer journey:
<img width="1971" height="798" alt="Image" src="https://github.com/user-attachments/assets/ff8d3bdc-8e7b-4484-b350-feda24fcbbfb" />
This relational structure enables conversion funnel analysis, traffic attribution, revenue analysis, A/B testing, and customer behavior evaluation.
## 1\.2 Data scope and integrity checks
Before analysis, the underlying data was profiled directly rather than assumed from a reference template. Two issues were identified and corrected:
- Several session-level fields (utm\_source, utm\_campaign, http\_referer) contained the literal text string 'NULL' instead of true SQL NULL values, caused by the CSV import process. These were converted to true NULL so that organic-search and direct-traffic sessions could be correctly identified.
- The full dataset spans three years (Mar 2012 - Mar 2015) and includes five successive landing page versions and a paid-social channel that only appears from 2014 onward. To keep this report internally consistent and avoid comparing periods with fundamentally different traffic mixes, the analysis below is scoped to Year 1 (Mar 19, 2012 - Mar 19, 2013), which is the only period where every test (/home vs /lander-1, /billing vs /billing-2) has a valid, time-overlapping control group.
## 1\.3 Tables used

| **Table**          | **Role in this analysis**                                               |
| :----------------- | :---------------------------------------------------------------------- |
| website\_sessions  | Session-level traffic source, device type, timestamp                    |
| website\_pageviews | Page-level events used to build landing pages and the conversion funnel |
| orders             | Order-level revenue and item count                                      |

--- 
# 2\. Objectives
- Tell the story of Year 1 growth using trended session, order and conversion data.
- Identify which marketing channels are driving that growth, and how efficiently.
- Quantify, with statistically sound methodology, whether the landing page and billing page tests produced a real improvement.
- Check whether the first new product launch (The Forever Love Bear) measurably changed customer purchasing behavior.
---

# 3\. Analysis and Visualization
## Q1. How did sessions and orders trend over Year 1?

```sql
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
```
<img width="1350" height="675" alt="Image" src="https://github.com/user-attachments/assets/dc7967c1-8dad-4a78-9eba-e41bc6402814" />

<img width="1350" height="570" alt="Image" src="https://github.com/user-attachments/assets/a101d1d1-ce8e-4479-8e40-8ad8e34809d8" />

**Insight:** Sessions grew roughly 7x over the year (1,879 to a peak of 14,011 in November), and the conversion rate nearly doubled, from 3.19% to a Year-1 high of 6.93% in February 2013. Growth is not simply a traffic story: the site is converting a growing share of that traffic, which is the healthier version of growth to report to the board. November's session spike (14,011, well above the surrounding months) lines up with typical holiday shopping seasonality for a toy retailer and is worth flagging as a one-off peak rather than a new baseline.
## Q2. How has the traffic channel mix evolved month over month?
```sql
SELECT  
    DATEFROMPARTS(YEAR(ws.created_at), MONTH(ws.created_at), 1) AS year_month,  
    CASE  
        WHEN ws.utm_source IS NOT NULL THEN ws.utm_source + ' - ' + ISNULL(ws.utm_campaign,'n/a')  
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
GROUP BY DATEFROMPARTS(YEAR(ws.created_at), MONTH(ws.created_at), 1), ...  
ORDER BY year_month, sessions DESC;
```
<img width="1425" height="750" alt="Image" src="https://github.com/user-attachments/assets/5b47fd9c-6ebc-4aa6-8fc1-3b02a27b0a28" />

**Insight:** gsearch nonbrand fell from 98.6% of traffic in March 2012 to roughly 60-65% by early 2013 - not because it shrank, but because bsearch nonbrand (introduced around August 2012) and organic/direct traffic both grew steadily alongside it. By January 2013, organic search and direct traffic combined already made up close to 20% of sessions, indicating the brand is starting to generate some traffic on its own rather than relying entirely on paid search.
## Q3. Which channels convert best?

```sql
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
```
<img width="1275" height="630" alt="Image" src="https://github.com/user-attachments/assets/af2ddccb-c423-4a5b-989c-b5ad2dcd2635" />

**Insight:** gsearch nonbrand brings by far the most volume (56,262 sessions) but has the lowest conversion rate of any channel at 4.24%. Every smaller channel converts better: bsearch brand leads at 6.28%, followed by gsearch brand (6.16%), organic search (5.80%) and direct (5.52%). This is the classic volume-versus-quality trade-off - gsearch nonbrand is still the right channel to fund because of its scale, but the gap suggests there is real headroom to improve nonbrand conversion (for example through better landing pages, which Q4 examines directly), rather than assuming more nonbrand spend alone will keep lifting orders at the same rate.
## Q4. Did the new /lander-1 landing page outperform /home?
*Scope note: this comparison is restricted to gsearch nonbrand sessions between Jun 19, 2012 and Mar 10, 2013 - the only channel and page combination where /home and /lander-1 ran concurrently as a true control/treatment split. Other channels (bsearch, organic, direct) were never routed to /lander-1 and are excluded from this specific test.*

```sql
-- session's first pageview within the test window, restricted to  
-- gsearch nonbrand, landing page = /home or /lander-1  
WITH session_first_pv AS (...), session_landing_page AS (...)  
SELECT landing_page,  
    COUNT(DISTINCT website_session_id) AS sessions,  
    COUNT(DISTINCT o.order_id) AS orders,  
    ROUND(COUNT(DISTINCT o.order_id) * 100.0  
        / COUNT(DISTINCT website_session_id), 2) AS cvr_pct  
FROM session_landing_page slp  
LEFT JOIN orders o ON slp.website_session_id = o.website_session_id  
GROUP BY landing_page;
```

<img width="900" height="630" alt="Image" src="https://github.com/user-attachments/assets/422c1594-1e49-4c76-a24f-2ba5eaa8e093" />

|**Landing page**|**Sessions**|**Orders**|**CVR**|
| :- | :- | :- | :- |
|/home (control)|2,328|75|3\.22%|
|/lander-1 (test)|38,086|1,679|4\.41%|

**Insight:** /lander-1 converts at 4.41% versus 3.22% for /home - a 1.19 percentage point, or roughly 37% relative, lift. Given the /lander-1 sample (38,086 sessions) is far larger than /home's (2,328, since most gsearch nonbrand traffic was routed to the test), this is a meaningful and directionally clear result, though the /home comparison group is small enough that the gap should still be read as strongly suggestive rather than formally proven without a significance test.
## Q5. Did the new /billing-2 page increase revenue per session?
*Scope note: both billing pages existed simultaneously only between Sep 10, 2012 and Jan 5, 2013 - after that date /billing was retired. This is the only period where the comparison is a true concurrent test rather than a before/after comparison confounded by seasonality.*

```sql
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
```

<img width="900" height="630" alt="Image" src="https://github.com/user-attachments/assets/82cad29e-14be-4bd3-945f-a4b63e82f2e7" />

**Insight:** /billing-2 generated $31.02 in revenue per session versus $22.64 for /billing - an $8.38 lift, roughly 37% higher, on almost identical sample sizes (1,650 vs 1,656 sessions). Because the sample sizes are near-equal and the window is a genuine concurrent overlap, this is the cleanest test result in the whole report and the one the board can act on with the most confidence.
## Q6. Did the first new product launch change purchasing behavior?
*The Forever Love Bear launched on Jan 6, 2013. Orders placed in the 30 days before versus the 30 days after launch were compared.*

```sql
SELECT  
    CASE WHEN o.created_at < '2013-01-06' THEN 'pre-launch' ELSE 'post-launch' END AS period,  
    COUNT(DISTINCT o.order_id) AS total_orders,  
    ROUND(AVG(CAST(o.items_purchased AS FLOAT)), 2) AS avg_items_per_order,  
    ROUND(SUM(o.price_usd) * 1.0 / COUNT(DISTINCT o.order_id), 2) AS aov  
FROM orders o  
WHERE o.created_at BETWEEN DATEADD(DAY,-30,'2013-01-06') AND DATEADD(DAY,30,'2013-01-06')  
GROUP BY CASE WHEN o.created_at < '2013-01-06' THEN 'pre-launch' ELSE 'post-launch'
```

<img width="975" height="630" alt="Image" src="https://github.com/user-attachments/assets/6c12c7a2-a325-4068-94ba-8d6e17e1fb80" />

|**Period**|**Orders**|**Avg items/order**|**AOV**|
| :- | :- | :- | :- |
|Pre-launch|445|1|$49.99|
|Post-launch|371|1|$51.39|

**Insight:** Average order value rose modestly from $49.99 to $51.39 (+2.8%) after the new product launched - consistent with some customers choosing the newer, slightly higher-priced item rather than the original Mr. Fuzzy. However, items per order stayed flat at 1 in both periods, meaning the launch did not drive any cross-sell or basket-size increase; it appears to have shifted which single product customers buy rather than how many. Order count also fell from 445 to 371 in the post-launch window, which given Q1's seasonality (this window straddles the January dip after the November/December peak) is more likely a seasonal effect than a launch effect - this should be revisited with a longer post-launch window once more data is available.
## Q7. What does the full funnel look like for /home versus /lander-1?
*This extends the Q4 result by showing where in the funnel /lander-1 pulls ahead of /home, using the same gsearch-nonbrand, concurrent-window scope.*

```sql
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
```

<img width="1275" height="675" alt="Image" src="https://github.com/user-attachments/assets/0b8b42ab-02b0-4dfe-8091-170cf4341d63" />

**Insight:** /lander-1 leads /home at every single step of the funnel, and the gap is largest at the very first step: 47.41% of /lander-1 sessions click through to /products versus 41.37% for /home (a 6-point gap). By the thank-you page the gap narrows to about 1.2 points (4.41% vs 3.22%). This pattern indicates /lander-1's advantage comes primarily from a stronger first impression that pulls more visitors into the funnel at all - not from fixing a specific downstream step like checkout or shipping. Any future landing page iteration should prioritize protecting or improving that top-of-funnel engagement rate.
# 4\. Insight Summary and Recommendations
## 4\.1 Key insights
- Year 1 growth is real, not just traffic inflation: sessions grew ~7x while conversion rate nearly doubled (3.19% to 6.93%), meaning the site got better at converting visitors, not just more crowded.
- gsearch nonbrand supplies the majority of volume (56,262 sessions) but converts worst of all channels (4.24%) - every other channel, including the smaller bsearch brand (6.28%), converts better.
- The /lander-1 landing page test is a clear win: +1.19pp conversion rate (37% relative lift) over /home, driven mainly by a stronger top-of-funnel pull rather than fixing checkout friction.
- The /billing-2 test is the cleanest and most confident result in this report: +$8.38 revenue per session (37% relative lift), measured on two almost equal-sized concurrent samples.
- The Forever Love Bear launch shifted purchasing toward the new product (AOV +2.8%) but did not increase basket size (items/order flat at 1) - it substituted, rather than added to, demand.
## 4\.2 Recommendations
- Scale /lander-1 for gsearch nonbrand traffic and continue optimizing top-of-funnel engagement, especially the transition to `/products`.
- Replace /billing with /billing-2 and use revenue per session as the standard metric for future checkout experiments.
- Optimize gsearch nonbrand conversion before increasing spend, as the channel has strong volume but weak efficiency.
- For future product launches, focus on increasing basket size through bundles and cross-sells to turn AOV gains into incremental revenue.
- Continue Year 2 analysis with controlled test design (clean time windows, verified segments, concurrent comparisons) before making scaling decisions.

***Note on methodology:** All figures in this report were pulled directly from the website\_sessions, website\_pageviews and orders tables via T-SQL on SQL Server, scoped strictly to Year 1 (Mar 19 2012 - Mar 19 2013) and, for the two A/B tests, to the verified concurrent windows where both page versions were live. Channel and URL values were profiled from the data before being hard-coded into any query.*
