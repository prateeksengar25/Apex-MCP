/**
 * Customer 360 overview for MCP agents.
 * Single account name input returns structured account, contact, event, opportunity, and case insight.
 */
global with sharing class Customer360OverviewService {
    /**
     * Returns a Customer 360 snapshot for each requested account name.
     *
     * @param requests Invocable requests containing accountName.
     * @return Structured overview results optimized for agent reasoning.
     */
    @InvocableMethod(
        label='Get Customer 360 Overview'
        description='Returns a structured Customer 360 snapshot for an account name: firmographics, contacts, events, opportunity buckets, and cases. Supports fuzzy account name matching with summaries and flags.'
    )
    global static List<OverviewResult> getCustomer360Overview(
        List<OverviewRequest> requests
    ) {
        List<OverviewResult> results = new List<OverviewResult>();

        if (requests == null || requests.isEmpty()) {
            results.add(buildNotFoundResult(null, 'Account name is required.'));
            return results;
        }

        for (OverviewRequest request : requests) {
            results.add(buildOverviewForRequest(request));
        }

        return results;
    }

    /**
     * Builds one overview result for a single invocable request.
     */
    private static OverviewResult buildOverviewForRequest(OverviewRequest request) {
        String accountName = request == null ? null : request.accountName;
        AccountSelector.AccountResolution resolution = AccountSelector.resolveByName(
            accountName
        );

        if (!resolution.accountFound) {
            return buildNotFoundResult(accountName, resolution.message);
        }

        Account account = AccountSelector.selectByIdForOverview(resolution.account.Id);
        if (account == null) {
            return buildNotFoundResult(
                accountName,
                'Account is not accessible for the running user.'
            );
        }

        Id accountId = account.Id;
        Date today = Date.today();

        List<Contact> contacts = ContactSelector.selectByAccountId(
            accountId,
            Customer360Constants.MAX_CONTACTS
        );
        List<Event> events = EventSelector.selectByAccountWhatId(accountId);
        List<Opportunity> opportunities = OpportunitySelector.selectByAccountIdForOverview(
            accountId
        );
        List<Case> openCases = CaseSelector.selectOpenByAccountId(accountId);
        List<Case> recentClosedCases = CaseSelector.selectRecentClosedByAccountId(accountId);

        OpportunityBuckets buckets = bucketOpportunities(opportunities, today);

        OverviewResult result = new OverviewResult();
        result.accountFound = true;
        result.matchType = resolution.matchType;
        result.message = null;
        result.resolvedAccountName = account.Name;
        result.accountId = account.Id;
        result.asOfDate = today;
        result.account = mapAccountInfo(account);
        result.contacts = buildContactsSection(contacts);
        result.events = buildEventsSection(events, today);
        result.opportunities = buildOpportunitiesSection(buckets, today);
        result.cases = buildCasesSection(openCases, recentClosedCases);
        result.flags = buildFlags(
            account,
            events,
            buckets,
            openCases,
            today
        );
        result.engagementLevel = computeEngagementLevel(result.flags, account, today);
        result.overviewSummary = buildOverviewSummary(
            account,
            result.contacts,
            result.events,
            result.opportunities,
            result.cases,
            result.engagementLevel
        );

        return result;
    }

    /**
     * Builds a not-found result without throwing an exception.
     */
    private static OverviewResult buildNotFoundResult(
        String accountName,
        String message
    ) {
        OverviewResult result = new OverviewResult();
        result.accountFound = false;
        result.matchType = null;
        result.message = String.isBlank(message)
            ? 'No account found matching: ' + accountName
            : message;
        result.resolvedAccountName = null;
        result.accountId = null;
        result.asOfDate = Date.today();
        result.overviewSummary = null;
        result.engagementLevel = null;
        result.account = null;
        result.contacts = null;
        result.events = null;
        result.opportunities = null;
        result.cases = null;
        result.flags = null;
        return result;
    }

    /**
     * Maps Account sObject fields to the overview DTO.
     */
    private static AccountInfo mapAccountInfo(Account account) {
        AccountInfo info = new AccountInfo();
        info.name = account.Name;
        info.type = account.Type;
        info.industry = account.Industry;
        info.annualRevenue = account.AnnualRevenue;
        info.numberOfEmployees = account.NumberOfEmployees;
        info.billingCity = account.BillingCity;
        info.billingState = account.BillingState;
        info.billingCountry = account.BillingCountry;
        info.phone = account.Phone;
        info.website = account.Website;
        info.ownerName = account.Owner == null ? null : account.Owner.Name;
        info.rating = account.Rating;
        info.lastActivityDate = account.LastActivityDate;
        info.createdDate = account.CreatedDate == null
            ? null
            : account.CreatedDate.date();
        return info;
    }

    /**
     * Builds the contacts section with counts and primary contact name.
     */
    private static ContactsSection buildContactsSection(List<Contact> contacts) {
        ContactsSection section = new ContactsSection();
        section.totalCount = contacts.size();
        section.returnedCount = contacts.size();
        section.truncated = contacts.size() >= Customer360Constants.MAX_CONTACTS;
        section.primaryContactName = contacts.isEmpty() ? null : contacts[0].Name;
        section.items = new List<ContactInfo>();

        for (Contact contact : contacts) {
            ContactInfo item = new ContactInfo();
            item.name = contact.Name;
            item.title = contact.Title;
            item.email = contact.Email;
            item.phone = contact.Phone;
            item.department = contact.Department;
            item.lastModifiedDate = contact.LastModifiedDate == null
                ? null
                : contact.LastModifiedDate.date();
            section.items.add(item);
        }

        return section;
    }

    /**
     * Builds the events section with timing labels and next event summary.
     */
    private static EventsSection buildEventsSection(List<Event> events, Date today) {
        EventsSection section = new EventsSection();
        section.windowDescription =
            'Past ' +
            String.valueOf(Customer360Constants.EVENT_PAST_DAYS) +
            ' days through next ' +
            String.valueOf(Customer360Constants.EVENT_FUTURE_DAYS) +
            ' days';
        section.items = new List<EventInfo>();

        Integer upcomingCount = 0;
        Integer recentPastCount = 0;
        Datetime now = Datetime.now();

        for (Event eventRecord : events) {
            EventInfo item = new EventInfo();
            item.subject = eventRecord.Subject;
            item.startDateTime = eventRecord.StartDateTime;
            item.endDateTime = eventRecord.EndDateTime;
            item.type = eventRecord.EventSubtype;
            item.location = eventRecord.Location;
            item.ownerName = eventRecord.Owner == null
                ? null
                : eventRecord.Owner.Name;

            if (eventRecord.StartDateTime != null && eventRecord.StartDateTime >= now) {
                item.timingLabel = Customer360Constants.EVENT_TIMING_UPCOMING;
                upcomingCount++;
            } else {
                item.timingLabel = Customer360Constants.EVENT_TIMING_RECENT_PAST;
                recentPastCount++;
            }

            if (eventRecord.StartDateTime != null) {
                item.daysFromToday = today.daysBetween(
                    eventRecord.StartDateTime.date()
                );
            }

            section.items.add(item);
        }

        section.upcomingCount = upcomingCount;
        section.recentPastCount = recentPastCount;
        section.nextEventSummary = buildNextEventSummary(section.items);
        return section;
    }

    /**
     * Returns a short summary for the next upcoming event, if any.
     */
    private static String buildNextEventSummary(List<EventInfo> eventItems) {
        for (EventInfo item : eventItems) {
            if (item.timingLabel == Customer360Constants.EVENT_TIMING_UPCOMING) {
                String startLabel = item.startDateTime == null
                    ? 'TBD'
                    : item.startDateTime.format('yyyy-MM-dd HH:mm');
                return (item.subject == null ? 'Event' : item.subject) +
                    ' — ' +
                    startLabel;
            }
        }
        return null;
    }

    /**
     * Buckets opportunities into closed won, open pipeline, and closed lost lists.
     */
    private static OpportunityBuckets bucketOpportunities(
        List<Opportunity> opportunities,
        Date today
    ) {
        OpportunityBuckets buckets = new OpportunityBuckets();
        buckets.closedWon = new List<Opportunity>();
        buckets.openPipeline = new List<Opportunity>();
        buckets.closedLost = new List<Opportunity>();

        for (Opportunity opportunity : opportunities) {
            if (opportunity.IsClosed == true) {
                if (opportunity.IsWon == true) {
                    buckets.closedWon.add(opportunity);
                } else {
                    buckets.closedLost.add(opportunity);
                }
            } else {
                buckets.openPipeline.add(opportunity);
            }
        }

        return buckets;
    }

    /**
     * Builds opportunity bucket sections with totals, summaries, and top deals.
     */
    private static OpportunitiesSection buildOpportunitiesSection(
        OpportunityBuckets buckets,
        Date today
    ) {
        OpportunitiesSection section = new OpportunitiesSection();
        section.closedWon = buildOpportunityBucket(
            buckets.closedWon,
            today,
            false
        );
        section.openPipeline = buildOpenPipelineBucket(buckets.openPipeline, today);
        section.closedLost = buildOpportunityBucket(
            buckets.closedLost,
            today,
            false
        );
        return section;
    }

    /**
     * Builds a closed-won or closed-lost opportunity bucket summary.
     */
    private static OpportunityBucketSummary buildOpportunityBucket(
        List<Opportunity> opportunities,
        Date today,
        Boolean includePipelineMetrics
    ) {
        OpportunityBucketSummary summary = new OpportunityBucketSummary();
        summary.count = opportunities.size();
        summary.totalAmount = sumAmounts(opportunities);
        summary.topDeals = mapTopDeals(opportunities, today, includePipelineMetrics);
        summary.summary = summary.count +
            ' deal(s) totaling ' +
            formatCurrency(summary.totalAmount);
        return summary;
    }

    /**
     * Builds the open pipeline bucket with weighted amount and close-soon count.
     */
    private static OpenPipelineBucketSummary buildOpenPipelineBucket(
        List<Opportunity> opportunities,
        Date today
    ) {
        OpenPipelineBucketSummary summary = new OpenPipelineBucketSummary();
        summary.count = opportunities.size();
        summary.totalAmount = sumAmounts(opportunities);
        summary.weightedAmount = computeWeightedAmount(opportunities);
        summary.dealsClosingWithin30Days = countDealsClosingWithinDays(
            opportunities,
            today,
            30
        );
        summary.topDeals = mapTopDeals(opportunities, today, true);
        summary.summary =
            summary.count +
            ' open deal(s); ' +
            formatCurrency(summary.totalAmount) +
            ' pipeline; weighted ' +
            formatCurrency(summary.weightedAmount);
        return summary;
    }

    /**
     * Maps top opportunities to deal DTOs for agent consumption.
     */
    private static List<OpportunityDealInfo> mapTopDeals(
        List<Opportunity> opportunities,
        Date today,
        Boolean includeOpenMetrics
    ) {
        List<Opportunity> sortedOpportunities = new List<Opportunity>(opportunities);
        sortedOpportunities.sort(new OpportunityAmountComparator());

        List<OpportunityDealInfo> deals = new List<OpportunityDealInfo>();
        Integer limitCount = Math.min(
            sortedOpportunities.size(),
            Customer360Constants.MAX_TOP_DEALS_PER_BUCKET
        );

        for (Integer index = 0; index < limitCount; index++) {
            Opportunity opportunity = sortedOpportunities[index];
            OpportunityDealInfo deal = new OpportunityDealInfo();
            deal.name = opportunity.Name;
            deal.amount = opportunity.Amount;
            deal.stageName = opportunity.StageName;
            deal.probability = opportunity.Probability;
            deal.closeDate = opportunity.CloseDate;
            deal.ownerName = opportunity.Owner == null
                ? null
                : opportunity.Owner.Name;

            if (includeOpenMetrics && opportunity.CloseDate != null) {
                deal.daysUntilClose = today.daysBetween(opportunity.CloseDate);
            }

            deals.add(deal);
        }

        return deals;
    }

    /**
     * Sums opportunity Amount values treating null as zero.
     */
    private static Decimal sumAmounts(List<Opportunity> opportunities) {
        Decimal total = 0;
        for (Opportunity opportunity : opportunities) {
            total += opportunity.Amount == null ? 0 : opportunity.Amount;
        }
        return total;
    }

    /**
     * Computes probability-weighted pipeline value for open opportunities.
     */
    private static Decimal computeWeightedAmount(List<Opportunity> opportunities) {
        Decimal weightedTotal = 0;
        for (Opportunity opportunity : opportunities) {
            Decimal amount = opportunity.Amount == null ? 0 : opportunity.Amount;
            Decimal probability = opportunity.Probability == null
                ? 0
                : opportunity.Probability;
            weightedTotal += amount * (probability / 100);
        }
        return weightedTotal;
    }

    /**
     * Counts open opportunities closing within the provided day threshold.
     */
    private static Integer countDealsClosingWithinDays(
        List<Opportunity> opportunities,
        Date today,
        Integer dayThreshold
    ) {
        Integer count = 0;
        for (Opportunity opportunity : opportunities) {
            if (opportunity.CloseDate == null) {
                continue;
            }
            Integer daysUntilClose = today.daysBetween(opportunity.CloseDate);
            if (daysUntilClose >= 0 && daysUntilClose <= dayThreshold) {
                count++;
            }
        }
        return count;
    }

    /**
     * Builds the cases section for open and recently closed cases.
     */
    private static CasesSection buildCasesSection(
        List<Case> openCases,
        List<Case> recentClosedCases
    ) {
        CasesSection section = new CasesSection();
        section.openCount = openCases.size();
        section.recentClosedCount = recentClosedCases.size();
        section.hasEscalatedOpen = hasHighPriorityOpenCase(openCases);
        section.openItems = mapOpenCases(openCases);
        section.recentClosedItems = mapRecentClosedCases(recentClosedCases);

        Integer highPriorityOpenCount = countHighPriorityOpenCases(openCases);
        section.summary =
            section.openCount +
            ' open case(s) (' +
            highPriorityOpenCount +
            ' high priority); ' +
            section.recentClosedCount +
            ' closed in last ' +
            String.valueOf(Customer360Constants.RECENT_CLOSED_CASE_DAYS) +
            ' days';

        return section;
    }

    /**
     * Maps open Case records to overview DTOs.
     */
    private static List<CaseInfo> mapOpenCases(List<Case> openCases) {
        List<CaseInfo> items = new List<CaseInfo>();
        for (Case caseRecord : openCases) {
            CaseInfo item = new CaseInfo();
            item.caseNumber = caseRecord.CaseNumber;
            item.subject = caseRecord.Subject;
            item.status = caseRecord.Status;
            item.priority = caseRecord.Priority;
            item.createdDate = caseRecord.CreatedDate == null
                ? null
                : caseRecord.CreatedDate.date();
            item.ownerName = caseRecord.Owner == null
                ? null
                : caseRecord.Owner.Name;
            items.add(item);
        }
        return items;
    }

    /**
     * Maps recently closed Case records to overview DTOs.
     */
    private static List<ClosedCaseInfo> mapRecentClosedCases(List<Case> closedCases) {
        List<ClosedCaseInfo> items = new List<ClosedCaseInfo>();
        for (Case caseRecord : closedCases) {
            ClosedCaseInfo item = new ClosedCaseInfo();
            item.caseNumber = caseRecord.CaseNumber;
            item.subject = caseRecord.Subject;
            item.status = caseRecord.Status;
            item.closedDate = caseRecord.ClosedDate == null
                ? null
                : caseRecord.ClosedDate.date();
            items.add(item);
        }
        return items;
    }

    /**
     * Returns true when any open case has High priority.
     */
    private static Boolean hasHighPriorityOpenCase(List<Case> openCases) {
        return countHighPriorityOpenCases(openCases) > 0;
    }

    /**
     * Counts open cases with High priority.
     */
    private static Integer countHighPriorityOpenCases(List<Case> openCases) {
        Integer count = 0;
        for (Case caseRecord : openCases) {
            if (caseRecord.Priority == Customer360Constants.CASE_PRIORITY_HIGH) {
                count++;
            }
        }
        return count;
    }

    /**
     * Builds shortcut flags for agent reasoning.
     */
    private static OverviewFlags buildFlags(
        Account account,
        List<Event> events,
        OpportunityBuckets buckets,
        List<Case> openCases,
        Date today
    ) {
        OverviewFlags flags = new OverviewFlags();
        flags.hasOpenCases = !openCases.isEmpty();
        flags.hasHighPriorityOpenCase = hasHighPriorityOpenCase(openCases);
        flags.hasUpcomingEvent = hasUpcomingEvent(events);
        flags.hasOverdueOpenOpportunity = hasOverdueOpenOpportunity(
            buckets.openPipeline,
            today
        );
        flags.noRecentActivity = isNoRecentActivity(account, today);
        return flags;
    }

    /**
     * Returns true when at least one event starts in the future.
     */
    private static Boolean hasUpcomingEvent(List<Event> events) {
        Datetime now = Datetime.now();
        for (Event eventRecord : events) {
            if (eventRecord.StartDateTime != null && eventRecord.StartDateTime >= now) {
                return true;
            }
        }
        return false;
    }

    /**
     * Returns true when an open opportunity close date is before today.
     */
    private static Boolean hasOverdueOpenOpportunity(
        List<Opportunity> openOpportunities,
        Date today
    ) {
        for (Opportunity opportunity : openOpportunities) {
            if (opportunity.CloseDate != null && opportunity.CloseDate < today) {
                return true;
            }
        }
        return false;
    }

    /**
     * Returns true when account last activity is older than the configured threshold.
     */
    private static Boolean isNoRecentActivity(Account account, Date today) {
        if (account.LastActivityDate == null) {
            return true;
        }
        Integer daysSinceActivity = account.LastActivityDate.daysBetween(today);
        return daysSinceActivity > Customer360Constants.NO_RECENT_ACTIVITY_DAYS;
    }

    /**
     * Computes engagement level from flags and account activity.
     */
    private static String computeEngagementLevel(
        OverviewFlags flags,
        Account account,
        Date today
    ) {
        if (flags == null) {
            return Customer360Constants.ENGAGEMENT_QUIET;
        }

        if (
            flags.hasHighPriorityOpenCase ||
            flags.hasOverdueOpenOpportunity ||
            (flags.noRecentActivity && flags.hasOpenCases)
        ) {
            return Customer360Constants.ENGAGEMENT_AT_RISK;
        }

        if (
            flags.hasUpcomingEvent ||
            (!flags.noRecentActivity && !flags.hasOpenCases)
        ) {
            return Customer360Constants.ENGAGEMENT_ACTIVE;
        }

        if (!flags.noRecentActivity || flags.hasOpenCases) {
            return Customer360Constants.ENGAGEMENT_ACTIVE;
        }

        return Customer360Constants.ENGAGEMENT_QUIET;
    }

    /**
     * Builds a one-paragraph executive summary for agents.
     */
    private static String buildOverviewSummary(
        Account account,
        ContactsSection contacts,
        EventsSection events,
        OpportunitiesSection opportunities,
        CasesSection casesSection,
        String engagementLevel
    ) {
        String industryLabel = String.isBlank(account.Industry)
            ? 'account'
            : account.Industry + ' account';
        Decimal openPipelineAmount = opportunities == null ||
            opportunities.openPipeline == null
            ? 0
            : (opportunities.openPipeline.totalAmount == null
                  ? 0
                  : opportunities.openPipeline.totalAmount);
        Integer openCaseCount = casesSection == null ? 0 : casesSection.openCount;
        String nextEvent = events == null ? null : events.nextEventSummary;

        String summary =
            industryLabel +
            ' ' +
            account.Name +
            ' with ' +
            formatCurrency(openPipelineAmount) +
            ' open pipeline and ' +
            openCaseCount +
            ' open support case(s).';

        if (!String.isBlank(nextEvent)) {
            summary += ' Next event: ' + nextEvent + '.';
        }

        summary += ' Overall engagement: ' + engagementLevel + '.';
        return summary;
    }

    /**
     * Formats currency amounts for human-readable summaries.
     */
    private static String formatCurrency(Decimal amount) {
        Decimal safeAmount = amount == null ? 0 : amount;
        return '$' + safeAmount.setScale(0).format();
    }

    /**
     * Internal holder for opportunity bucket lists prior to DTO mapping.
     */
    private class OpportunityBuckets {
        public List<Opportunity> closedWon;
        public List<Opportunity> openPipeline;
        public List<Opportunity> closedLost;
    }

    /**
     * Sorts opportunities by Amount descending with nulls last.
     */
    private class OpportunityAmountComparator implements Comparator<Opportunity> {
        public Integer compare(Opportunity left, Opportunity right) {
            Decimal leftAmount = left.Amount == null ? -1 : left.Amount;
            Decimal rightAmount = right.Amount == null ? -1 : right.Amount;
            if (leftAmount == rightAmount) {
                return 0;
            }
            return leftAmount > rightAmount ? -1 : 1;
        }
    }

    global class OverviewRequest {
        @InvocableVariable(
            required=true
            description='Required. Account name to look up. Supports partial matching (e.g. Acme matches Acme Corporation). Do not pass Salesforce Id.'
        )
        global String accountName;
    }

    global class OverviewResult {
        @InvocableVariable(description='False when no account matched; agent should ask the user to clarify the name.')
        global Boolean accountFound;

        @InvocableVariable(description='exact or partial when accountFound is true.')
        global String matchType;

        @InvocableVariable(description='Human-readable message when accountFound is false.')
        global String message;

        @InvocableVariable(description='Resolved Account Name after matching.')
        global String resolvedAccountName;

        @InvocableVariable(description='Resolved Account Id after matching.')
        global Id accountId;

        @InvocableVariable(description='Org date used for relative windows (ISO date).')
        global Date asOfDate;

        @InvocableVariable(description='One-paragraph executive summary for agent reasoning.')
        global String overviewSummary;

        @InvocableVariable(description='Active, Quiet, or At Risk engagement signal.')
        global String engagementLevel;

        @InvocableVariable(description='Core account firmographics.')
        global AccountInfo account;

        @InvocableVariable(description='Associated contacts (max 25).')
        global ContactsSection contacts;

        @InvocableVariable(description='Upcoming and recent events (90/60 day window, max 20).')
        global EventsSection events;

        @InvocableVariable(description='Opportunities grouped as Closed Won, Open Pipeline, and Closed Lost.')
        global OpportunitiesSection opportunities;

        @InvocableVariable(description='Open and recently closed cases.')
        global CasesSection cases;

        @InvocableVariable(description='Quick boolean signals for agent shortcuts.')
        global OverviewFlags flags;
    }

    global class AccountInfo {
        @InvocableVariable global String name;
        @InvocableVariable global String type;
        @InvocableVariable global String industry;
        @InvocableVariable global Decimal annualRevenue;
        @InvocableVariable global Integer numberOfEmployees;
        @InvocableVariable global String billingCity;
        @InvocableVariable global String billingState;
        @InvocableVariable global String billingCountry;
        @InvocableVariable global String phone;
        @InvocableVariable global String website;
        @InvocableVariable global String ownerName;
        @InvocableVariable global String rating;
        @InvocableVariable global Date lastActivityDate;
        @InvocableVariable global Date createdDate;
    }

    global class ContactsSection {
        @InvocableVariable global Integer totalCount;
        @InvocableVariable global Integer returnedCount;
        @InvocableVariable global Boolean truncated;
        @InvocableVariable global String primaryContactName;
        @InvocableVariable global List<ContactInfo> items;
    }

    global class ContactInfo {
        @InvocableVariable global String name;
        @InvocableVariable global String title;
        @InvocableVariable global String email;
        @InvocableVariable global String phone;
        @InvocableVariable global String department;
        @InvocableVariable global Date lastModifiedDate;
    }

    global class EventsSection {
        @InvocableVariable global String windowDescription;
        @InvocableVariable global Integer upcomingCount;
        @InvocableVariable global Integer recentPastCount;
        @InvocableVariable global String nextEventSummary;
        @InvocableVariable global List<EventInfo> items;
    }

    global class EventInfo {
        @InvocableVariable global String subject;
        @InvocableVariable global Datetime startDateTime;
        @InvocableVariable global Datetime endDateTime;
        @InvocableVariable(
            description='Event subtype (standard Event field EventSubtype). Task Type is not used on Event.'
        )
        global String type;
        @InvocableVariable global String location;
        @InvocableVariable global String ownerName;
        @InvocableVariable global String timingLabel;
        @InvocableVariable global Integer daysFromToday;
    }

    global class OpportunitiesSection {
        @InvocableVariable global OpportunityBucketSummary closedWon;
        @InvocableVariable global OpenPipelineBucketSummary openPipeline;
        @InvocableVariable global OpportunityBucketSummary closedLost;
    }

    global class OpportunityBucketSummary {
        @InvocableVariable global Integer count;
        @InvocableVariable global Decimal totalAmount;
        @InvocableVariable global String summary;
        @InvocableVariable global List<OpportunityDealInfo> topDeals;
    }

    global class OpenPipelineBucketSummary {
        @InvocableVariable global Integer count;
        @InvocableVariable global Decimal totalAmount;
        @InvocableVariable global Decimal weightedAmount;
        @InvocableVariable global Integer dealsClosingWithin30Days;
        @InvocableVariable global String summary;
        @InvocableVariable global List<OpportunityDealInfo> topDeals;
    }

    global class OpportunityDealInfo {
        @InvocableVariable global String name;
        @InvocableVariable global Decimal amount;
        @InvocableVariable global String stageName;
        @InvocableVariable global Decimal probability;
        @InvocableVariable global Date closeDate;
        @InvocableVariable global String ownerName;
        @InvocableVariable global Integer daysUntilClose;
    }

    global class CasesSection {
        @InvocableVariable global Integer openCount;
        @InvocableVariable global Integer recentClosedCount;
        @InvocableVariable global Boolean hasEscalatedOpen;
        @InvocableVariable global String summary;
        @InvocableVariable global List<CaseInfo> openItems;
        @InvocableVariable global List<ClosedCaseInfo> recentClosedItems;
    }

    global class CaseInfo {
        @InvocableVariable global String caseNumber;
        @InvocableVariable global String subject;
        @InvocableVariable global String status;
        @InvocableVariable global String priority;
        @InvocableVariable global Date createdDate;
        @InvocableVariable global String ownerName;
    }

    global class ClosedCaseInfo {
        @InvocableVariable global String caseNumber;
        @InvocableVariable global String subject;
        @InvocableVariable global String status;
        @InvocableVariable global Date closedDate;
    }

    global class OverviewFlags {
        @InvocableVariable global Boolean hasOpenCases;
        @InvocableVariable global Boolean hasHighPriorityOpenCase;
        @InvocableVariable global Boolean hasUpcomingEvent;
        @InvocableVariable global Boolean hasOverdueOpenOpportunity;
        @InvocableVariable global Boolean noRecentActivity;
    }
}
