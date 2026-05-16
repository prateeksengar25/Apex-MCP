/**
 * Event data access for Customer 360 overview queries.
 */
public inherited sharing class EventSelector {
    /**
     * Returns account-related events within the Customer 360 event window.
     * Window: past 90 days through next 60 days from now, max 20 rows.
     *
     * @param accountId Account Id used as Event WhatId.
     * @return Events ordered by StartDateTime ascending.
     */
    public static List<Event> selectByAccountWhatId(Id accountId) {
        if (accountId == null) {
            return new List<Event>();
        }

        Datetime windowStart = Datetime.now()
            .addDays(-1 * Customer360Constants.EVENT_PAST_DAYS);
        Datetime windowEnd = Datetime.now()
            .addDays(Customer360Constants.EVENT_FUTURE_DAYS);

        return [
            SELECT
                Id,
                Subject,
                StartDateTime,
                EndDateTime,
                EventSubtype,
                Location,
                Owner.Name,
                WhatId
            FROM Event
            WHERE
                WhatId = :accountId
                AND StartDateTime >= :windowStart
                AND StartDateTime <= :windowEnd
            WITH USER_MODE
            ORDER BY StartDateTime ASC
            LIMIT :Customer360Constants.MAX_EVENTS
        ];
    }
}
