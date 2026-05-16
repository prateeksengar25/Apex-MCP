/**
 * Shared limits and date windows for Customer 360 Overview queries and summaries.
 */
public class Customer360Constants {
    public static final Integer MAX_CONTACTS = 25;
    public static final Integer MAX_EVENTS = 20;
    public static final Integer MAX_OPPORTUNITIES = 100;
    public static final Integer MAX_OPEN_CASES = 25;
    public static final Integer MAX_RECENT_CLOSED_CASES = 10;
    public static final Integer MAX_TOP_DEALS_PER_BUCKET = 5;

    public static final Integer EVENT_PAST_DAYS = 90;
    public static final Integer EVENT_FUTURE_DAYS = 60;
    public static final Integer CLOSED_OPPORTUNITY_LOOKBACK_DAYS = 730;
    public static final Integer RECENT_CLOSED_CASE_DAYS = 180;
    public static final Integer NO_RECENT_ACTIVITY_DAYS = 90;
    public static final Integer OPPORTUNITY_OVERDUE_DAYS = 0;

    public static final String MATCH_TYPE_EXACT = 'exact';
    public static final String MATCH_TYPE_PARTIAL = 'partial';

    public static final String ENGAGEMENT_ACTIVE = 'Active';
    public static final String ENGAGEMENT_QUIET = 'Quiet';
    public static final String ENGAGEMENT_AT_RISK = 'At Risk';

    public static final String EVENT_TIMING_UPCOMING = 'upcoming';
    public static final String EVENT_TIMING_RECENT_PAST = 'recentPast';

    public static final String CASE_PRIORITY_HIGH = 'High';
}
