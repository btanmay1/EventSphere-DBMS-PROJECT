-- ============================================================
--  EVENTSPHERE — Complete SQL & PL/SQL Implementation
--  Oracle-compatible SQL
--  Updated: Full feature set including large event infrastructure,
--  dynamic pricing, ticket resale, date requests, and host flow
-- ============================================================


-- ============================================================
--  SECTION 1: SCHEMA CREATION (DDL)
-- ============================================================

-- ------------------------------------------------------------
--  1.1  DISTRICTS
-- ------------------------------------------------------------
CREATE TABLE Districts (
    district_id     NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name            VARCHAR2(100)   NOT NULL,
    state           VARCHAR2(100)   NOT NULL,
    country         VARCHAR2(100)   DEFAULT 'India' NOT NULL,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT uq_district_name UNIQUE (name, state)
);

-- ------------------------------------------------------------
--  1.2  USERS
-- ------------------------------------------------------------
CREATE TABLE Users (
    user_id         NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username        VARCHAR2(50)    NOT NULL UNIQUE,
    email           VARCHAR2(150)   NOT NULL UNIQUE,
    password_hash   VARCHAR2(255)   NOT NULL,
    full_name       VARCHAR2(150)   NOT NULL,
    phone           VARCHAR2(20),
    district_id     NUMBER          REFERENCES Districts(district_id),
    role            VARCHAR2(20)    DEFAULT 'user'
                                    CHECK (role IN ('user', 'host', 'admin')),
    host_requested  NUMBER(1)       DEFAULT 0 CHECK (host_requested IN (0,1)),
    is_active       NUMBER(1)       DEFAULT 1 CHECK (is_active IN (0,1)),
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP
);

-- ------------------------------------------------------------
--  1.3  INTERESTS / TAGS
-- ------------------------------------------------------------
CREATE TABLE Interests (
    interest_id     NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name            VARCHAR2(100)   NOT NULL UNIQUE
);

CREATE TABLE UserInterests (
    user_id         NUMBER  NOT NULL REFERENCES Users(user_id) ON DELETE CASCADE,
    interest_id     NUMBER  NOT NULL REFERENCES Interests(interest_id) ON DELETE CASCADE,
    PRIMARY KEY (user_id, interest_id)
);

-- ------------------------------------------------------------
--  1.4  VENUES
-- ------------------------------------------------------------
CREATE TABLE Venues (
    venue_id        NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name            VARCHAR2(200)   NOT NULL,
    address         VARCHAR2(400)   NOT NULL,
    district_id     NUMBER          REFERENCES Districts(district_id),
    capacity        NUMBER          NOT NULL CHECK (capacity > 0),
    has_parking     NUMBER(1)       DEFAULT 0 CHECK (has_parking IN (0,1)),
    total_parking   NUMBER          DEFAULT 0,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP
);

-- ------------------------------------------------------------
--  1.5  CATEGORIES
-- ------------------------------------------------------------
CREATE TABLE Categories (
    category_id     NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name            VARCHAR2(100)   NOT NULL UNIQUE,
    description     VARCHAR2(500)
);

-- ------------------------------------------------------------
--  1.6  EVENTS
-- ------------------------------------------------------------
CREATE TABLE Events (
    event_id            NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    host_id             NUMBER          NOT NULL REFERENCES Users(user_id),
    venue_id            NUMBER          REFERENCES Venues(venue_id),
    category_id         NUMBER          REFERENCES Categories(category_id),
    district_id         NUMBER          REFERENCES Districts(district_id),
    title               VARCHAR2(300)   NOT NULL,
    description         CLOB,
    event_date          DATE            NOT NULL,
    start_time          TIMESTAMP       NOT NULL,
    end_time            TIMESTAMP       NOT NULL,
    total_seats         NUMBER          NOT NULL CHECK (total_seats > 0),
    available_seats     NUMBER          NOT NULL CHECK (available_seats >= 0),
    base_price          NUMBER(10,2)    DEFAULT 0 CHECK (base_price >= 0),
    current_price       NUMBER(10,2)    DEFAULT 0 CHECK (current_price >= 0),
    dynamic_pricing     NUMBER(1)       DEFAULT 0 CHECK (dynamic_pricing IN (0,1)),
    participation_mode  VARCHAR2(20)    DEFAULT 'public'
                                        CHECK (participation_mode IN ('public','restricted','private','date_request')),
    visibility          VARCHAR2(20)    DEFAULT 'global'
                                        CHECK (visibility IN ('global','district')),
    status              VARCHAR2(20)    DEFAULT 'draft'
                                        CHECK (status IN ('draft','published','cancelled','completed')),
    has_food_options    NUMBER(1)       DEFAULT 0 CHECK (has_food_options IN (0,1)),
    has_parking         NUMBER(1)       DEFAULT 0 CHECK (has_parking IN (0,1)),
    has_volunteers      NUMBER(1)       DEFAULT 0 CHECK (has_volunteers IN (0,1)),
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT chk_seats CHECK (available_seats <= total_seats),
    CONSTRAINT chk_times  CHECK (end_time > start_time)
);

-- Tags on events (many-to-many with Interests)
CREATE TABLE EventTags (
    event_id        NUMBER  NOT NULL REFERENCES Events(event_id) ON DELETE CASCADE,
    interest_id     NUMBER  NOT NULL REFERENCES Interests(interest_id) ON DELETE CASCADE,
    PRIMARY KEY (event_id, interest_id)
);

-- ------------------------------------------------------------
--  1.7  INVITES  (Private events)
-- ------------------------------------------------------------
CREATE TABLE Invites (
    invite_id       NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        NUMBER          NOT NULL REFERENCES Events(event_id) ON DELETE CASCADE,
    invite_code     VARCHAR2(64)    NOT NULL UNIQUE,
    created_by      NUMBER          NOT NULL REFERENCES Users(user_id),
    max_uses        NUMBER          DEFAULT 1,
    uses_so_far     NUMBER          DEFAULT 0,
    expires_at      TIMESTAMP,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP
);

-- ------------------------------------------------------------
--  1.8  EVENT REQUESTS  (Restricted events)
-- ------------------------------------------------------------
CREATE TABLE EventRequests (
    request_id      NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        NUMBER          NOT NULL REFERENCES Events(event_id) ON DELETE CASCADE,
    user_id         NUMBER          NOT NULL REFERENCES Users(user_id) ON DELETE CASCADE,
    message         VARCHAR2(1000),
    status          VARCHAR2(20)    DEFAULT 'pending'
                                    CHECK (status IN ('pending','approved','rejected')),
    reviewed_at     TIMESTAMP,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT uq_request UNIQUE (event_id, user_id)
);

-- ------------------------------------------------------------
--  1.9  BOOKINGS
-- ------------------------------------------------------------
CREATE TABLE Bookings (
    booking_id      NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        NUMBER          NOT NULL REFERENCES Events(event_id),
    user_id         NUMBER          NOT NULL REFERENCES Users(user_id),
    invite_id       NUMBER          REFERENCES Invites(invite_id),
    seats_booked    NUMBER          DEFAULT 1 CHECK (seats_booked > 0),
    status          VARCHAR2(20)    DEFAULT 'confirmed'
                                    CHECK (status IN ('confirmed','cancelled','attended')),
    booked_at       TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT uq_booking UNIQUE (event_id, user_id)
);

-- ------------------------------------------------------------
--  1.10  TICKETS
-- ------------------------------------------------------------
CREATE TABLE Tickets (
    ticket_id       NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id      NUMBER          NOT NULL REFERENCES Bookings(booking_id) ON DELETE CASCADE,
    ticket_code     VARCHAR2(100)   NOT NULL UNIQUE,
    issued_at       TIMESTAMP       DEFAULT SYSTIMESTAMP,
    is_used         NUMBER(1)       DEFAULT 0 CHECK (is_used IN (0,1)),
    checked_in_at   TIMESTAMP,
    checked_out_at  TIMESTAMP,
    checked_in_by   NUMBER          REFERENCES Users(user_id)  -- volunteer who scanned
);

-- ------------------------------------------------------------
--  1.11  PAYMENTS
-- ------------------------------------------------------------
CREATE TABLE Payments (
    payment_id      NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id      NUMBER          NOT NULL REFERENCES Bookings(booking_id),
    amount          NUMBER(10,2)    NOT NULL CHECK (amount >= 0),
    status          VARCHAR2(20)    DEFAULT 'pending'
                                    CHECK (status IN ('pending','completed','failed','refunded')),
    method          VARCHAR2(50),
    transaction_ref VARCHAR2(200),
    paid_at         TIMESTAMP,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP
);

-- ------------------------------------------------------------
--  1.12  WAITLIST
-- ------------------------------------------------------------
CREATE TABLE Waitlist (
    waitlist_id     NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        NUMBER          NOT NULL REFERENCES Events(event_id) ON DELETE CASCADE,
    user_id         NUMBER          NOT NULL REFERENCES Users(user_id) ON DELETE CASCADE,
    position        NUMBER          NOT NULL,
    status          VARCHAR2(20)    DEFAULT 'waiting'
                                    CHECK (status IN ('waiting','promoted','expired')),
    joined_at       TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT uq_waitlist UNIQUE (event_id, user_id)
);

-- ------------------------------------------------------------
--  1.13  COMPANION REQUESTS  (Social layer — attend together)
-- ------------------------------------------------------------
CREATE TABLE CompanionRequests (
    companion_id    NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        NUMBER          NOT NULL REFERENCES Events(event_id) ON DELETE CASCADE,
    posted_by       NUMBER          NOT NULL REFERENCES Users(user_id),
    matched_with    NUMBER          REFERENCES Users(user_id),
    message         VARCHAR2(500),
    status          VARCHAR2(20)    DEFAULT 'open'
                                    CHECK (status IN ('open','matched','closed')),
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP
);

-- ------------------------------------------------------------
--  1.14  DATE REQUESTS  (NEW)
--        Private date discovery — user posts a request
--        listing a venue/event they want to attend
--        Others apply and host picks a match
-- ------------------------------------------------------------
CREATE TABLE DateRequests (
    date_req_id     NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    posted_by       NUMBER          NOT NULL REFERENCES Users(user_id),
    event_id        NUMBER          REFERENCES Events(event_id) ON DELETE CASCADE,
    venue_id        NUMBER          REFERENCES Venues(venue_id),
    title           VARCHAR2(300)   NOT NULL,
    description     VARCHAR2(1000),
    preferred_date  DATE,
    status          VARCHAR2(20)    DEFAULT 'open'
                                    CHECK (status IN ('open','matched','closed')),
    matched_with    NUMBER          REFERENCES Users(user_id),
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP
);

CREATE TABLE DateApplications (
    application_id  NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    date_req_id     NUMBER          NOT NULL REFERENCES DateRequests(date_req_id) ON DELETE CASCADE,
    applicant_id    NUMBER          NOT NULL REFERENCES Users(user_id) ON DELETE CASCADE,
    message         VARCHAR2(500),
    status          VARCHAR2(20)    DEFAULT 'pending'
                                    CHECK (status IN ('pending','accepted','rejected')),
    applied_at      TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT uq_date_app UNIQUE (date_req_id, applicant_id)
);

-- ------------------------------------------------------------
--  1.15  NOTIFICATIONS
-- ------------------------------------------------------------
CREATE TABLE Notifications (
    notif_id        NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id         NUMBER          NOT NULL REFERENCES Users(user_id) ON DELETE CASCADE,
    message         VARCHAR2(500)   NOT NULL,
    type            VARCHAR2(50),
    is_read         NUMBER(1)       DEFAULT 0,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP
);

-- ------------------------------------------------------------
--  1.16  PAYMENT AUDIT LOG
-- ------------------------------------------------------------
CREATE TABLE PaymentAuditLog (
    log_id          NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payment_id      NUMBER,
    old_status      VARCHAR2(20),
    new_status      VARCHAR2(20),
    changed_at      TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- ------------------------------------------------------------
--  1.17  PARKING SLOTS  (NEW)
--        Parking zones per event, users select on booking
-- ------------------------------------------------------------
CREATE TABLE ParkingSlots (
    slot_id         NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        NUMBER          NOT NULL REFERENCES Events(event_id) ON DELETE CASCADE,
    zone            VARCHAR2(10)    NOT NULL,   -- e.g. A, B, C
    slot_number     VARCHAR2(20)    NOT NULL,   -- e.g. A-12
    is_available    NUMBER(1)       DEFAULT 1 CHECK (is_available IN (0,1)),
    CONSTRAINT uq_slot UNIQUE (event_id, slot_number)
);

CREATE TABLE BookingParkingSlot (
    id              NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id      NUMBER          NOT NULL REFERENCES Bookings(booking_id) ON DELETE CASCADE,
    slot_id         NUMBER          NOT NULL REFERENCES ParkingSlots(slot_id),
    CONSTRAINT uq_booking_slot UNIQUE (booking_id),
    CONSTRAINT uq_slot_booking UNIQUE (slot_id)
);

-- ------------------------------------------------------------
--  1.18  FOOD OPTIONS  (NEW)
--        Food items available at an event, chosen at booking
-- ------------------------------------------------------------
CREATE TABLE FoodOptions (
    food_id         NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        NUMBER          NOT NULL REFERENCES Events(event_id) ON DELETE CASCADE,
    name            VARCHAR2(200)   NOT NULL,
    description     VARCHAR2(500),
    price           NUMBER(8,2)     DEFAULT 0 CHECK (price >= 0),
    is_available    NUMBER(1)       DEFAULT 1 CHECK (is_available IN (0,1))
);

CREATE TABLE BookingFoodOptions (
    id              NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id      NUMBER          NOT NULL REFERENCES Bookings(booking_id) ON DELETE CASCADE,
    food_id         NUMBER          NOT NULL REFERENCES FoodOptions(food_id),
    quantity        NUMBER          DEFAULT 1 CHECK (quantity > 0),
    CONSTRAINT uq_booking_food UNIQUE (booking_id, food_id)
);

-- ------------------------------------------------------------
--  1.19  VOLUNTEERS  (NEW)
--        Volunteers assigned per event zone
--        Each booking is assigned one volunteer for check-in
-- ------------------------------------------------------------
CREATE TABLE Volunteers (
    volunteer_id    NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        NUMBER          NOT NULL REFERENCES Events(event_id) ON DELETE CASCADE,
    user_id         NUMBER          NOT NULL REFERENCES Users(user_id),
    assigned_zone   VARCHAR2(50),
    status          VARCHAR2(20)    DEFAULT 'active'
                                    CHECK (status IN ('active','inactive')),
    CONSTRAINT uq_volunteer UNIQUE (event_id, user_id)
);

CREATE TABLE BookingVolunteer (
    id              NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id      NUMBER          NOT NULL REFERENCES Bookings(booking_id) ON DELETE CASCADE,
    volunteer_id    NUMBER          NOT NULL REFERENCES Volunteers(volunteer_id),
    CONSTRAINT uq_booking_volunteer UNIQUE (booking_id)
);

-- ------------------------------------------------------------
--  1.20  TICKET LISTINGS  (NEW — Resale marketplace)
--        Users can list their confirmed ticket for resale
-- ------------------------------------------------------------
CREATE TABLE TicketListings (
    listing_id      NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ticket_id       NUMBER          NOT NULL REFERENCES Tickets(ticket_id),
    listed_by       NUMBER          NOT NULL REFERENCES Users(user_id),
    asking_price    NUMBER(10,2)    NOT NULL CHECK (asking_price > 0),
    status          VARCHAR2(20)    DEFAULT 'active'
                                    CHECK (status IN ('active','sold','cancelled')),
    listed_at       TIMESTAMP       DEFAULT SYSTIMESTAMP,
    sold_at         TIMESTAMP,
    bought_by       NUMBER          REFERENCES Users(user_id),
    CONSTRAINT uq_ticket_listing UNIQUE (ticket_id)
);

-- ------------------------------------------------------------
--  1.21  PRICE HISTORY  (NEW — Dynamic pricing log)
--        Tracks price changes per event over time
-- ------------------------------------------------------------
CREATE TABLE PriceHistory (
    history_id      NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        NUMBER          NOT NULL REFERENCES Events(event_id) ON DELETE CASCADE,
    old_price       NUMBER(10,2),
    new_price       NUMBER(10,2),
    occupancy_pct   NUMBER(5,2),    -- % seats filled at time of change
    changed_at      TIMESTAMP       DEFAULT SYSTIMESTAMP
);

-- ------------------------------------------------------------
--  1.22  REFUNDS  (NEW — Separate refund tracking)
-- ------------------------------------------------------------
CREATE TABLE Refunds (
    refund_id       NUMBER          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payment_id      NUMBER          NOT NULL REFERENCES Payments(payment_id),
    booking_id      NUMBER          NOT NULL REFERENCES Bookings(booking_id),
    amount          NUMBER(10,2)    NOT NULL CHECK (amount >= 0),
    reason          VARCHAR2(500),
    status          VARCHAR2(20)    DEFAULT 'pending'
                                    CHECK (status IN ('pending','processed','failed')),
    requested_at    TIMESTAMP       DEFAULT SYSTIMESTAMP,
    processed_at    TIMESTAMP
);


-- ============================================================
--  SECTION 2: INDEXES
-- ============================================================

CREATE INDEX idx_events_district_status   ON Events(district_id, status);
CREATE INDEX idx_events_host              ON Events(host_id);
CREATE INDEX idx_events_date              ON Events(event_date);
CREATE INDEX idx_events_mode              ON Events(participation_mode, status);
CREATE INDEX idx_bookings_event_status    ON Bookings(event_id, status);
CREATE INDEX idx_bookings_user            ON Bookings(user_id);
CREATE INDEX idx_waitlist_event_pos       ON Waitlist(event_id, position);
CREATE INDEX idx_companion_event_status   ON CompanionRequests(event_id, status);
CREATE INDEX idx_payment_booking          ON Payments(booking_id);
CREATE INDEX idx_users_district           ON Users(district_id);
CREATE INDEX idx_notif_user_read          ON Notifications(user_id, is_read);
CREATE INDEX idx_parking_event            ON ParkingSlots(event_id, is_available);
CREATE INDEX idx_food_event               ON FoodOptions(event_id);
CREATE INDEX idx_volunteer_event          ON Volunteers(event_id);
CREATE INDEX idx_listing_status           ON TicketListings(status);
CREATE INDEX idx_date_req_status          ON DateRequests(status);
CREATE INDEX idx_price_history_event      ON PriceHistory(event_id, changed_at);


-- ============================================================
--  SECTION 3: VIEWS
-- ============================================================

-- ------------------------------------------------------------
--  3.1  Event Summary View (host dashboard)
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW EventSummaryView AS
SELECT
    e.event_id,
    e.title,
    e.event_date,
    e.participation_mode,
    e.status,
    e.total_seats,
    e.available_seats,
    (e.total_seats - e.available_seats)             AS seats_booked,
    e.base_price,
    e.current_price,
    COUNT(DISTINCT b.booking_id)                    AS total_bookings,
    COUNT(DISTINCT w.waitlist_id)                   AS waitlist_count,
    NVL(SUM(p.amount), 0)                           AS total_revenue,
    u.username                                       AS host_username,
    d.name                                           AS district_name,
    c.name                                           AS category_name
FROM Events e
LEFT JOIN Bookings   b ON b.event_id  = e.event_id AND b.status = 'confirmed'
LEFT JOIN Payments   p ON p.booking_id = b.booking_id AND p.status = 'completed'
LEFT JOIN Waitlist   w ON w.event_id  = e.event_id AND w.status = 'waiting'
JOIN      Users      u ON u.user_id   = e.host_id
LEFT JOIN Districts  d ON d.district_id = e.district_id
LEFT JOIN Categories c ON c.category_id = e.category_id
GROUP BY e.event_id, e.title, e.event_date, e.participation_mode, e.status,
         e.total_seats, e.available_seats, e.base_price, e.current_price,
         u.username, d.name, c.name;

-- ------------------------------------------------------------
--  3.2  District Event Feed (hyperlocal discovery)
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW DistrictEventFeed AS
SELECT
    e.event_id,
    e.title,
    e.event_date,
    e.start_time,
    e.participation_mode,
    e.current_price,
    e.available_seats,
    e.has_food_options,
    e.has_parking,
    e.has_volunteers,
    d.name      AS district_name,
    c.name      AS category_name,
    v.name      AS venue_name,
    u.username  AS host_username
FROM Events e
JOIN      Users      u ON u.user_id    = e.host_id
LEFT JOIN Districts  d ON d.district_id = e.district_id
LEFT JOIN Categories c ON c.category_id = e.category_id
LEFT JOIN Venues     v ON v.venue_id   = e.venue_id
WHERE e.status     = 'published'
  AND e.event_date >= TRUNC(SYSDATE);

-- ------------------------------------------------------------
--  3.3  Attendee Dashboard View
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW AttendeeDashboard AS
SELECT
    b.user_id,
    b.booking_id,
    e.event_id,
    e.title,
    e.event_date,
    e.participation_mode,
    b.status        AS booking_status,
    b.seats_booked,
    p.amount        AS amount_paid,
    p.status        AS payment_status,
    t.ticket_code,
    t.is_used,
    t.checked_in_at,
    t.checked_out_at,
    ps.slot_number  AS parking_slot,
    fo.name         AS food_option
FROM Bookings b
JOIN  Events   e  ON e.event_id   = b.event_id
LEFT JOIN Payments p  ON p.booking_id  = b.booking_id
LEFT JOIN Tickets  t  ON t.booking_id  = b.booking_id
LEFT JOIN BookingParkingSlot bps ON bps.booking_id = b.booking_id
LEFT JOIN ParkingSlots       ps  ON ps.slot_id     = bps.slot_id
LEFT JOIN BookingFoodOptions bfo ON bfo.booking_id = b.booking_id
LEFT JOIN FoodOptions        fo  ON fo.food_id     = bfo.food_id;

-- ------------------------------------------------------------
--  3.4  Available Parking View
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW AvailableParkingView AS
SELECT
    ps.slot_id,
    ps.event_id,
    e.title         AS event_title,
    ps.zone,
    ps.slot_number
FROM ParkingSlots ps
JOIN Events e ON e.event_id = ps.event_id
WHERE ps.is_available = 1
  AND e.status = 'published';

-- ------------------------------------------------------------
--  3.5  Open Date Requests Feed
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW OpenDateRequestsFeed AS
SELECT
    dr.date_req_id,
    dr.title,
    dr.description,
    dr.preferred_date,
    u.username      AS posted_by,
    e.title         AS event_title,
    v.name          AS venue_name,
    dr.created_at
FROM DateRequests dr
JOIN Users u ON u.user_id = dr.posted_by
LEFT JOIN Events e ON e.event_id = dr.event_id
LEFT JOIN Venues v ON v.venue_id = dr.venue_id
WHERE dr.status = 'open';

-- ------------------------------------------------------------
--  3.6  Ticket Resale Marketplace View
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW TicketResaleMarket AS
SELECT
    tl.listing_id,
    tl.asking_price,
    tl.listed_at,
    e.event_id,
    e.title         AS event_title,
    e.event_date,
    e.current_price AS face_value,
    u.username      AS seller_username,
    d.name          AS district_name
FROM TicketListings tl
JOIN Tickets  t  ON t.ticket_id   = tl.ticket_id
JOIN Bookings b  ON b.booking_id  = t.booking_id
JOIN Events   e  ON e.event_id    = b.event_id
JOIN Users    u  ON u.user_id     = tl.listed_by
LEFT JOIN Districts d ON d.district_id = e.district_id
WHERE tl.status = 'active'
  AND e.event_date >= SYSDATE;


-- ============================================================
--  SECTION 4: PL/SQL STORED PROCEDURES
-- ============================================================

-- ------------------------------------------------------------
--  4.1  REQUEST_HOST_ROLE  (NEW)
--       Any user can request to become a host
--       Admin approves via APPROVE_HOST_ROLE
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE request_host_role(
    p_user_id   IN  NUMBER,
    p_status    OUT VARCHAR2
)
AS
    v_role  VARCHAR2(20);
BEGIN
    SELECT role INTO v_role FROM Users WHERE user_id = p_user_id;

    IF v_role = 'host' THEN
        p_status := 'ERROR: Already a host';
        RETURN;
    END IF;

    IF v_role = 'admin' THEN
        p_status := 'ERROR: Admins cannot request host role';
        RETURN;
    END IF;

    UPDATE Users SET host_requested = 1 WHERE user_id = p_user_id;

    INSERT INTO Notifications (user_id, message, type)
    VALUES (p_user_id, 'Your host role request has been submitted.', 'role');

    p_status := 'REQUESTED';
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END request_host_role;
/

-- ------------------------------------------------------------
--  4.2  APPROVE_HOST_ROLE  (NEW)
--       Admin approves or rejects a host role request
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE approve_host_role(
    p_admin_id  IN  NUMBER,
    p_user_id   IN  NUMBER,
    p_decision  IN  VARCHAR2,   -- 'approve' or 'reject'
    p_status    OUT VARCHAR2
)
AS
    v_admin_role    VARCHAR2(20);
    v_requested     NUMBER;
BEGIN
    SELECT role INTO v_admin_role FROM Users WHERE user_id = p_admin_id;

    IF v_admin_role != 'admin' THEN
        p_status := 'ERROR: Only admins can approve host roles';
        RETURN;
    END IF;

    SELECT host_requested INTO v_requested FROM Users WHERE user_id = p_user_id;

    IF v_requested = 0 THEN
        p_status := 'ERROR: No pending host request for this user';
        RETURN;
    END IF;

    -- FIX BUG 3: Accept both 'approve'/'approved' so callers using either convention work.
    -- Standardised to check 'approve' OR 'approved' for robustness.
    IF p_decision IN ('approve', 'approved') THEN
        UPDATE Users SET role = 'host', host_requested = 0 WHERE user_id = p_user_id;
        INSERT INTO Notifications (user_id, message, type)
        VALUES (p_user_id, 'Congratulations! Your host role has been approved.', 'role');
        p_status := 'APPROVED';
    ELSE
        UPDATE Users SET host_requested = 0 WHERE user_id = p_user_id;
        INSERT INTO Notifications (user_id, message, type)
        VALUES (p_user_id, 'Your host role request was not approved at this time.', 'role');
        p_status := 'REJECTED';
    END IF;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END approve_host_role;
/

-- ------------------------------------------------------------
--  4.3  CREATE_EVENT  (NEW)
--       Host creates an event — validates role,
--       sets initial price, flags infrastructure options
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE create_event(
    p_host_id       IN  NUMBER,
    p_title         IN  VARCHAR2,
    p_description   IN  VARCHAR2,
    p_venue_id      IN  NUMBER,
    p_category_id   IN  NUMBER,
    p_district_id   IN  NUMBER,
    p_event_date    IN  DATE,
    p_start_time    IN  TIMESTAMP,
    p_end_time      IN  TIMESTAMP,
    p_total_seats   IN  NUMBER,
    p_price         IN  NUMBER,
    p_mode          IN  VARCHAR2,
    p_visibility    IN  VARCHAR2,
    p_dynamic       IN  NUMBER   DEFAULT 0,
    p_food          IN  NUMBER   DEFAULT 0,
    p_parking       IN  NUMBER   DEFAULT 0,
    p_volunteers    IN  NUMBER   DEFAULT 0,
    p_event_id      OUT NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_role      VARCHAR2(20);
BEGIN
    -- Only hosts can create events
    SELECT role INTO v_role FROM Users WHERE user_id = p_host_id;

    IF v_role NOT IN ('host', 'admin') THEN
        p_status := 'ERROR: Only hosts can create events. Request host role first.';
        RETURN;
    END IF;

    IF p_end_time <= p_start_time THEN
        p_status := 'ERROR: End time must be after start time';
        RETURN;
    END IF;

    IF p_total_seats <= 0 THEN
        p_status := 'ERROR: Total seats must be greater than 0';
        RETURN;
    END IF;

    INSERT INTO Events (
        host_id, venue_id, category_id, district_id,
        title, description, event_date,
        start_time, end_time,
        total_seats, available_seats,
        base_price, current_price,
        dynamic_pricing,
        participation_mode, visibility, status,
        has_food_options, has_parking, has_volunteers
    ) VALUES (
        p_host_id, p_venue_id, p_category_id, p_district_id,
        p_title, p_description, p_event_date,
        p_start_time, p_end_time,
        p_total_seats, p_total_seats,
        p_price, p_price,
        p_dynamic,
        p_mode, p_visibility, 'draft',
        p_food, p_parking, p_volunteers
    ) RETURNING event_id INTO p_event_id;

    INSERT INTO Notifications (user_id, message, type)
    VALUES (p_host_id,
            'Event "' || p_title || '" created as draft. Publish when ready.', 'event');

    p_status := 'CREATED';
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END create_event;
/

-- ------------------------------------------------------------
--  4.4  PUBLISH_EVENT  (NEW)
--       Moves event from draft to published
--       Notifies users whose interests match the event tags
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE publish_event(
    p_event_id  IN  NUMBER,
    p_host_id   IN  NUMBER,
    p_status    OUT VARCHAR2
)
AS
    v_host_check    NUMBER;
    v_ev_status     VARCHAR2(20);
    v_title         VARCHAR2(300);
BEGIN
    SELECT host_id, status, title
    INTO   v_host_check, v_ev_status, v_title
    FROM   Events
    WHERE  event_id = p_event_id;

    IF v_host_check != p_host_id THEN
        p_status := 'ERROR: Not authorised — you are not the host';
        RETURN;
    END IF;

    IF v_ev_status != 'draft' THEN
        p_status := 'ERROR: Only draft events can be published';
        RETURN;
    END IF;

    UPDATE Events SET status = 'published' WHERE event_id = p_event_id;

    -- Notify all users whose interests match this event's tags
    INSERT INTO Notifications (user_id, message, type)
    SELECT DISTINCT ui.user_id,
           'New event matching your interests: "' || v_title || '"',
           'discovery'
    FROM   UserInterests ui
    JOIN   EventTags et ON et.interest_id = ui.interest_id
    WHERE  et.event_id = p_event_id
      AND  ui.user_id != p_host_id;

    p_status := 'PUBLISHED';
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END publish_event;
/

-- ------------------------------------------------------------
--  4.5  BOOK_EVENT
--       Atomically reserves a seat, issues ticket,
--       optionally assigns parking + food + volunteer
--       Routes to waitlist if full
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE book_event(
    p_event_id      IN  NUMBER,
    p_user_id       IN  NUMBER,
    p_seats         IN  NUMBER   DEFAULT 1,
    p_invite_id     IN  NUMBER   DEFAULT NULL,
    p_slot_id       IN  NUMBER   DEFAULT NULL,
    p_food_id       IN  NUMBER   DEFAULT NULL,
    p_food_qty      IN  NUMBER   DEFAULT 1,
    p_booking_id    OUT NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_mode          Events.participation_mode%TYPE;
    v_event_status  Events.status%TYPE;
    v_avail         NUMBER;
    v_price         NUMBER;
    v_already       NUMBER;
    v_wait_pos      NUMBER;
    v_ticket_code   VARCHAR2(100);
    v_slot_avail    NUMBER;
    v_volunteer_id  NUMBER;
BEGIN
    -- Lock the event row
    SELECT participation_mode, status, available_seats, current_price
    INTO   v_mode, v_event_status, v_avail, v_price
    FROM   Events
    WHERE  event_id = p_event_id
    FOR UPDATE;

    IF v_event_status != 'published' THEN
        p_status := 'ERROR: Event is not published';
        RETURN;
    END IF;

    SELECT COUNT(*) INTO v_already
    FROM   Bookings
    WHERE  event_id = p_event_id AND user_id = p_user_id AND status = 'confirmed';

    IF v_already > 0 THEN
        p_status := 'ERROR: Already booked for this event';
        RETURN;
    END IF;

    IF v_mode = 'private' AND p_invite_id IS NULL THEN
        p_status := 'ERROR: Invite required for private event';
        RETURN;
    END IF;

    -- Validate parking slot if requested
    IF p_slot_id IS NOT NULL THEN
        SELECT COUNT(*) INTO v_slot_avail
        FROM   ParkingSlots
        WHERE  slot_id = p_slot_id AND event_id = p_event_id AND is_available = 1;

        IF v_slot_avail = 0 THEN
            p_status := 'ERROR: Selected parking slot is not available';
            RETURN;
        END IF;
    END IF;

    IF v_avail >= p_seats THEN
        -- Confirm booking
        INSERT INTO Bookings (event_id, user_id, invite_id, seats_booked, status)
        VALUES (p_event_id, p_user_id, p_invite_id, p_seats, 'confirmed')
        RETURNING booking_id INTO p_booking_id;

        UPDATE Events
        SET    available_seats = available_seats - p_seats
        WHERE  event_id = p_event_id;

        IF p_invite_id IS NOT NULL THEN
            UPDATE Invites SET uses_so_far = uses_so_far + 1
            WHERE  invite_id = p_invite_id;
        END IF;

        -- Issue ticket
        v_ticket_code := 'TKT-' || p_event_id || '-' || p_user_id
                         || '-' || RAWTOHEX(SYS_GUID());
        INSERT INTO Tickets (booking_id, ticket_code)
        VALUES (p_booking_id, v_ticket_code);

        -- Assign parking slot if requested
        IF p_slot_id IS NOT NULL THEN
            INSERT INTO BookingParkingSlot (booking_id, slot_id)
            VALUES (p_booking_id, p_slot_id);

            UPDATE ParkingSlots SET is_available = 0 WHERE slot_id = p_slot_id;
        END IF;

        -- Assign food option if requested
        IF p_food_id IS NOT NULL THEN
            INSERT INTO BookingFoodOptions (booking_id, food_id, quantity)
            VALUES (p_booking_id, p_food_id, p_food_qty);
        END IF;

        -- Auto-assign the least-loaded volunteer for this event
        BEGIN
            SELECT volunteer_id INTO v_volunteer_id
            FROM (
                SELECT v.volunteer_id,
                       COUNT(bv.id) AS load_count
                FROM   Volunteers v
                LEFT JOIN BookingVolunteer bv ON bv.volunteer_id = v.volunteer_id
                WHERE  v.event_id = p_event_id AND v.status = 'active'
                GROUP BY v.volunteer_id
                ORDER BY load_count ASC
            )
            WHERE ROWNUM = 1;

            INSERT INTO BookingVolunteer (booking_id, volunteer_id)
            VALUES (p_booking_id, v_volunteer_id);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN NULL;  -- no volunteers assigned, skip
        END;

        -- Create pending payment record for paid events
        IF v_price > 0 THEN
            INSERT INTO Payments (booking_id, amount, status)
            VALUES (p_booking_id, v_price * p_seats, 'pending');
        END IF;

        INSERT INTO Notifications (user_id, message, type)
        VALUES (p_user_id,
                'Booking confirmed for event #' || p_event_id
                || '. Ticket: ' || v_ticket_code, 'booking');

        -- Recalculate dynamic price after booking (price rises as occupancy rises)
        -- Formula: base_price * (1 + occupancy_fraction), max 3x base
        UPDATE Events
        SET current_price = LEAST(
                base_price * (1 + (total_seats - available_seats) / NULLIF(total_seats, 0)),
                base_price * 3
            )
        WHERE event_id = p_event_id AND dynamic_pricing = 1;

        p_status := 'BOOKED';

    ELSE
        -- Route to waitlist
        SELECT NVL(MAX(position), 0) + 1 INTO v_wait_pos
        FROM   Waitlist
        WHERE  event_id = p_event_id AND status = 'waiting';

        INSERT INTO Waitlist (event_id, user_id, position, status)
        VALUES (p_event_id, p_user_id, v_wait_pos, 'waiting');

        INSERT INTO Notifications (user_id, message, type)
        VALUES (p_user_id,
                'Event #' || p_event_id || ' is full. Waitlist position: '
                || v_wait_pos, 'waitlist');

        p_status := 'WAITLISTED';
    END IF;

    COMMIT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END book_event;
/

-- ------------------------------------------------------------
--  4.6  CANCEL_BOOKING
--       Cancels booking, processes refund, frees parking,
--       promotes first waitlisted user automatically
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cancel_booking(
    p_booking_id    IN  NUMBER,
    p_user_id       IN  NUMBER,
    p_reason        IN  VARCHAR2 DEFAULT NULL,
    p_status        OUT VARCHAR2
)
AS
    v_event_id      NUMBER;
    v_seats         NUMBER;
    v_bstatus       VARCHAR2(20);
    v_next_user     NUMBER;
    v_wait_id       NUMBER;
    v_new_booking   NUMBER;
    v_dummy_status  VARCHAR2(100);
    v_payment_id    NUMBER;
    v_amount        NUMBER;
    v_slot_id       NUMBER;
BEGIN
    SELECT event_id, seats_booked, status
    INTO   v_event_id, v_seats, v_bstatus
    FROM   Bookings
    WHERE  booking_id = p_booking_id AND user_id = p_user_id
    FOR UPDATE;

    IF v_bstatus = 'cancelled' THEN
        p_status := 'ERROR: Booking already cancelled';
        RETURN;
    END IF;

    UPDATE Bookings SET status = 'cancelled' WHERE booking_id = p_booking_id;

    UPDATE Events
    SET    available_seats = available_seats + v_seats
    WHERE  event_id = v_event_id;

    -- Free up parking slot
    BEGIN
        SELECT slot_id INTO v_slot_id
        FROM   BookingParkingSlot WHERE booking_id = p_booking_id;

        UPDATE ParkingSlots SET is_available = 1 WHERE slot_id = v_slot_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN NULL;
    END;

    -- Process refund for completed payments
    BEGIN
        SELECT payment_id, amount INTO v_payment_id, v_amount
        FROM   Payments
        WHERE  booking_id = p_booking_id AND status = 'completed';

        UPDATE Payments SET status = 'refunded' WHERE payment_id = v_payment_id;

        INSERT INTO Refunds (payment_id, booking_id, amount, reason, status)
        VALUES (v_payment_id, p_booking_id, v_amount, p_reason, 'pending');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN NULL;
    END;

    -- Promote first waitlisted user
    BEGIN
        SELECT waitlist_id, user_id
        INTO   v_wait_id, v_next_user
        FROM   Waitlist
        WHERE  event_id = v_event_id AND status = 'waiting'
        ORDER  BY position ASC
        FETCH  FIRST 1 ROWS ONLY;

        UPDATE Waitlist SET status = 'promoted' WHERE waitlist_id = v_wait_id;

        book_event(
            p_event_id   => v_event_id,
            p_user_id    => v_next_user,
            p_seats      => 1,
            p_booking_id => v_new_booking,
            p_status     => v_dummy_status
        );

        IF v_dummy_status != 'BOOKED' THEN
            -- Promotion failed, revert waitlist status
            UPDATE Waitlist SET status = 'waiting' WHERE waitlist_id = v_wait_id;
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN NULL;
    END;

    INSERT INTO Notifications (user_id, message, type)
    VALUES (p_user_id,
            'Booking #' || p_booking_id || ' has been cancelled.', 'booking');

    p_status := 'CANCELLED';
    COMMIT;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_status := 'ERROR: Booking not found';
        ROLLBACK;
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END cancel_booking;
/

-- ------------------------------------------------------------
--  4.7  APPROVE_REQUEST
--       Host approves or rejects a restricted event request
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE approve_request(
    p_request_id    IN  NUMBER,
    p_host_id       IN  NUMBER,
    p_decision      IN  VARCHAR2,
    p_status        OUT VARCHAR2
)
AS
    v_event_id      NUMBER;
    v_user_id       NUMBER;
    v_host_check    NUMBER;
    v_req_status    VARCHAR2(20);
    v_booking_id    NUMBER;
    v_book_status   VARCHAR2(100);
BEGIN
    SELECT er.event_id, er.user_id, er.status
    INTO   v_event_id, v_user_id, v_req_status
    FROM   EventRequests er
    WHERE  er.request_id = p_request_id
    FOR UPDATE;

    IF v_req_status != 'pending' THEN
        p_status := 'ERROR: Request already reviewed';
        RETURN;
    END IF;

    SELECT COUNT(*) INTO v_host_check
    FROM   Events WHERE event_id = v_event_id AND host_id = p_host_id;

    IF v_host_check = 0 THEN
        p_status := 'ERROR: Not authorised — you are not the host';
        RETURN;
    END IF;

    UPDATE EventRequests
    SET    status = p_decision, reviewed_at = SYSTIMESTAMP
    WHERE  request_id = p_request_id;

    IF p_decision = 'approved' THEN
        book_event(
            p_event_id   => v_event_id,
            p_user_id    => v_user_id,
            p_seats      => 1,
            p_booking_id => v_booking_id,
            p_status     => v_book_status
        );
        INSERT INTO Notifications (user_id, message, type)
        VALUES (v_user_id,
                'Your request for event #' || v_event_id
                || ' was approved! ' || v_book_status, 'booking');
    ELSE
        INSERT INTO Notifications (user_id, message, type)
        VALUES (v_user_id,
                'Your request for event #' || v_event_id
                || ' was not approved.', 'booking');
    END IF;

    p_status := 'DONE: ' || UPPER(p_decision);
    COMMIT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END approve_request;
/

-- ------------------------------------------------------------
--  4.8  GENERATE_INVITE
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE generate_invite(
    p_event_id      IN  NUMBER,
    p_host_id       IN  NUMBER,
    p_max_uses      IN  NUMBER   DEFAULT 1,
    p_valid_hours   IN  NUMBER   DEFAULT 72,
    p_invite_code   OUT VARCHAR2,
    p_status        OUT VARCHAR2
)
AS
    v_mode      Events.participation_mode%TYPE;
    v_host_chk  NUMBER;
BEGIN
    SELECT participation_mode INTO v_mode
    FROM   Events WHERE event_id = p_event_id;

    IF v_mode NOT IN ('private', 'restricted') THEN
        p_status := 'ERROR: Invites are only for private or restricted events';
        RETURN;
    END IF;

    SELECT COUNT(*) INTO v_host_chk
    FROM   Events WHERE event_id = p_event_id AND host_id = p_host_id;

    IF v_host_chk = 0 THEN
        p_status := 'ERROR: Not authorised';
        RETURN;
    END IF;

    p_invite_code := 'INV-' || p_event_id || '-'
                     || DBMS_RANDOM.STRING('X', 10);

    INSERT INTO Invites (event_id, invite_code, created_by, max_uses, expires_at)
    VALUES (p_event_id, p_invite_code, p_host_id, p_max_uses,
            SYSTIMESTAMP + NUMTODSINTERVAL(p_valid_hours, 'HOUR'));

    p_status := 'CREATED';
    COMMIT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END generate_invite;
/

-- ------------------------------------------------------------
--  4.9  POST_DATE_REQUEST  (NEW)
--       User posts a date request linked to an event or venue
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE post_date_request(
    p_user_id       IN  NUMBER,
    p_event_id      IN  NUMBER   DEFAULT NULL,
    p_venue_id      IN  NUMBER   DEFAULT NULL,
    p_title         IN  VARCHAR2,
    p_description   IN  VARCHAR2,
    p_pref_date     IN  DATE     DEFAULT NULL,
    p_req_id        OUT NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_existing  NUMBER;
BEGIN
    IF p_event_id IS NULL AND p_venue_id IS NULL THEN
        p_status := 'ERROR: Provide at least an event or venue';
        RETURN;
    END IF;

    -- One open date request per user per event
    SELECT COUNT(*) INTO v_existing
    FROM   DateRequests
    WHERE  posted_by = p_user_id
      AND  NVL(event_id, -1) = NVL(p_event_id, -1)
      AND  status = 'open';

    IF v_existing > 0 THEN
        p_status := 'ERROR: You already have an open date request for this event';
        RETURN;
    END IF;

    INSERT INTO DateRequests (posted_by, event_id, venue_id, title, description, preferred_date, status)
    VALUES (p_user_id, p_event_id, p_venue_id, p_title, p_description, p_pref_date, 'open')
    RETURNING date_req_id INTO p_req_id;

    p_status := 'POSTED';
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END post_date_request;
/

-- ------------------------------------------------------------
--  4.10  APPLY_DATE_REQUEST  (NEW)
--        Another user applies to a date request
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE apply_date_request(
    p_date_req_id   IN  NUMBER,
    p_applicant_id  IN  NUMBER,
    p_message       IN  VARCHAR2,
    p_app_id        OUT NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_poster    NUMBER;
    v_req_stat  VARCHAR2(20);
BEGIN
    SELECT posted_by, status INTO v_poster, v_req_stat
    FROM   DateRequests WHERE date_req_id = p_date_req_id;

    IF v_req_stat != 'open' THEN
        p_status := 'ERROR: This date request is no longer open';
        RETURN;
    END IF;

    IF v_poster = p_applicant_id THEN
        p_status := 'ERROR: Cannot apply to your own date request';
        RETURN;
    END IF;

    INSERT INTO DateApplications (date_req_id, applicant_id, message)
    VALUES (p_date_req_id, p_applicant_id, p_message)
    RETURNING application_id INTO p_app_id;

    INSERT INTO Notifications (user_id, message, type)
    VALUES (v_poster,
            'Someone applied to your date request #' || p_date_req_id, 'date');

    p_status := 'APPLIED';
    COMMIT;
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        p_status := 'ERROR: Already applied to this request';
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END apply_date_request;
/

-- ------------------------------------------------------------
--  4.11  SELECT_DATE_MATCH  (NEW)
--        Poster accepts one applicant and closes the request
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE select_date_match(
    p_date_req_id   IN  NUMBER,
    p_poster_id     IN  NUMBER,
    p_app_id        IN  NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_applicant NUMBER;
    v_poster    NUMBER;
    v_req_stat  VARCHAR2(20);
BEGIN
    SELECT posted_by, status INTO v_poster, v_req_stat
    FROM   DateRequests WHERE date_req_id = p_date_req_id FOR UPDATE;

    IF v_poster != p_poster_id THEN
        p_status := 'ERROR: Not your date request';
        RETURN;
    END IF;

    IF v_req_stat != 'open' THEN
        p_status := 'ERROR: Request already closed or matched';
        RETURN;
    END IF;

    SELECT applicant_id INTO v_applicant
    FROM   DateApplications
    WHERE  application_id = p_app_id AND date_req_id = p_date_req_id;

    -- Accept selected applicant
    UPDATE DateApplications SET status = 'accepted'
    WHERE  application_id = p_app_id;

    -- Reject all other applicants
    UPDATE DateApplications SET status = 'rejected'
    WHERE  date_req_id = p_date_req_id AND application_id != p_app_id;

    -- Close the date request
    UPDATE DateRequests
    SET    status = 'matched', matched_with = v_applicant
    WHERE  date_req_id = p_date_req_id;

    INSERT INTO Notifications (user_id, message, type)
    VALUES (v_applicant,
            'Your application for date request #' || p_date_req_id
            || ' was accepted!', 'date');

    p_status := 'MATCHED';
    COMMIT;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_status := 'ERROR: Application not found';
        ROLLBACK;
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END select_date_match;
/

-- ------------------------------------------------------------
--  4.12  LIST_TICKET_FOR_RESALE  (NEW)
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE list_ticket_for_resale(
    p_ticket_id     IN  NUMBER,
    p_user_id       IN  NUMBER,
    p_asking_price  IN  NUMBER,
    p_listing_id    OUT NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_booking_user  NUMBER;
    v_is_used       NUMBER;
    v_event_date    DATE;
    v_bstatus       VARCHAR2(20);
    v_already       NUMBER;
BEGIN
    -- Verify ticket belongs to this user and is valid
    SELECT b.user_id, t.is_used, e.event_date, b.status
    INTO   v_booking_user, v_is_used, v_event_date, v_bstatus
    FROM   Tickets t
    JOIN   Bookings b ON b.booking_id = t.booking_id
    JOIN   Events   e ON e.event_id   = b.event_id
    WHERE  t.ticket_id = p_ticket_id;

    IF v_booking_user != p_user_id THEN
        p_status := 'ERROR: This ticket does not belong to you';
        RETURN;
    END IF;

    IF v_is_used = 1 THEN
        p_status := 'ERROR: Cannot resell a used ticket';
        RETURN;
    END IF;

    IF v_bstatus = 'cancelled' THEN
        p_status := 'ERROR: Cannot resell a cancelled booking ticket';
        RETURN;
    END IF;

    IF v_event_date < SYSDATE THEN
        p_status := 'ERROR: Cannot resell ticket for a past event';
        RETURN;
    END IF;

    -- Check not already listed
    SELECT COUNT(*) INTO v_already
    FROM   TicketListings
    WHERE  ticket_id = p_ticket_id AND status = 'active';

    IF v_already > 0 THEN
        p_status := 'ERROR: Ticket is already listed for resale';
        RETURN;
    END IF;

    INSERT INTO TicketListings (ticket_id, listed_by, asking_price, status)
    VALUES (p_ticket_id, p_user_id, p_asking_price, 'active')
    RETURNING listing_id INTO p_listing_id;

    p_status := 'LISTED';
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END list_ticket_for_resale;
/

-- ------------------------------------------------------------
--  4.13  BUY_RESALE_TICKET  (NEW)
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE buy_resale_ticket(
    p_listing_id    IN  NUMBER,
    p_buyer_id      IN  NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_ticket_id     NUMBER;
    v_seller_id     NUMBER;
    v_price         NUMBER;
    v_lst_status    VARCHAR2(20);
    v_old_booking   NUMBER;
    v_event_id      NUMBER;
    v_new_booking   NUMBER;
BEGIN
    SELECT ticket_id, listed_by, asking_price, status
    INTO   v_ticket_id, v_seller_id, v_price, v_lst_status
    FROM   TicketListings
    WHERE  listing_id = p_listing_id
    FOR UPDATE;

    IF v_lst_status != 'active' THEN
        p_status := 'ERROR: Listing is no longer active';
        RETURN;
    END IF;

    IF v_seller_id = p_buyer_id THEN
        p_status := 'ERROR: Cannot buy your own listing';
        RETURN;
    END IF;

    -- Check buyer doesn't already have a confirmed booking for this event
    DECLARE
        v_already_booked NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_already_booked
        FROM   Bookings b
        JOIN   Tickets  t ON t.booking_id = b.booking_id
        WHERE  t.ticket_id = v_ticket_id
          AND  b.user_id   = p_buyer_id
          AND  b.status    = 'confirmed';

        IF v_already_booked > 0 THEN
            p_status := 'ERROR: You already have a confirmed booking for this event';
            RETURN;
        END IF;
    END;

    -- Transfer ticket ownership: update booking user
    SELECT booking_id INTO v_old_booking
    FROM   Tickets WHERE ticket_id = v_ticket_id;

    SELECT event_id INTO v_event_id
    FROM   Bookings WHERE booking_id = v_old_booking;

    -- Cancel old booking
    UPDATE Bookings SET status = 'cancelled' WHERE booking_id = v_old_booking;

    -- FIX BUG 2: Restore the seat freed by the cancellation above.
    -- buy_resale_ticket uses direct DML (not cancel_booking proc), so
    -- available_seats is never incremented otherwise.  We restore +1 here
    -- so trg_prevent_overbook passes on the immediately-following INSERT,
    -- then decrement again for the buyer's booking — net change = 0.
    UPDATE Events
    SET    available_seats = available_seats + 1
    WHERE  event_id = v_event_id;

    -- Create new booking for buyer, capture its ID
    INSERT INTO Bookings (event_id, user_id, seats_booked, status)
    VALUES (v_event_id, p_buyer_id, 1, 'confirmed')
    RETURNING booking_id INTO v_new_booking;

    -- Decrement available_seats for the buyer's confirmed booking
    UPDATE Events
    SET    available_seats = available_seats - 1
    WHERE  event_id = v_event_id;

    -- Update ticket to point to new booking
    UPDATE Tickets
    SET    booking_id = v_new_booking
    WHERE  ticket_id = v_ticket_id;

    -- Mark listing as sold
    UPDATE TicketListings
    SET    status = 'sold', sold_at = SYSTIMESTAMP, bought_by = p_buyer_id
    WHERE  listing_id = p_listing_id;

    -- Record payment for buyer
    INSERT INTO Payments (booking_id, amount, status)
    VALUES (v_new_booking, v_price, 'pending');

    INSERT INTO Notifications (user_id, message, type)
    VALUES (p_buyer_id, 'You bought a resale ticket! Listing #' || p_listing_id, 'resale');

    INSERT INTO Notifications (user_id, message, type)
    VALUES (v_seller_id, 'Your ticket listing #' || p_listing_id || ' was sold.', 'resale');

    p_status := 'PURCHASED';
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END buy_resale_ticket;
/

-- ------------------------------------------------------------
--  4.14  CHECKIN_ATTENDEE  (NEW)
--        Volunteer scans ticket for check-in
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE checkin_attendee(
    p_ticket_code   IN  VARCHAR2,
    p_volunteer_id  IN  NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_ticket_id     NUMBER;
    v_is_used       NUMBER;
    v_event_id      NUMBER;
    v_user_id       NUMBER;
    v_vol_event     NUMBER;
    v_vol_user_id   NUMBER;   -- FIX BUG 1: user_id of the volunteer (for FK to Users)
BEGIN
    SELECT t.ticket_id, t.is_used, b.event_id, b.user_id
    INTO   v_ticket_id, v_is_used, v_event_id, v_user_id
    FROM   Tickets t
    JOIN   Bookings b ON b.booking_id = t.booking_id
    WHERE  t.ticket_code = p_ticket_code AND b.status = 'confirmed';

    IF v_is_used = 1 THEN
        p_status := 'ERROR: Ticket already used';
        RETURN;
    END IF;

    -- Verify volunteer belongs to this event
    SELECT COUNT(*) INTO v_vol_event
    FROM   Volunteers
    WHERE  volunteer_id = p_volunteer_id AND event_id = v_event_id AND status = 'active';

    IF v_vol_event = 0 THEN
        p_status := 'ERROR: Volunteer not assigned to this event';
        RETURN;
    END IF;

    -- FIX BUG 1: Resolve volunteer's user_id so the FK to Users(user_id) is satisfied.
    -- Tickets.checked_in_by REFERENCES Users(user_id), not Volunteers(volunteer_id).
    SELECT user_id INTO v_vol_user_id
    FROM   Volunteers WHERE volunteer_id = p_volunteer_id;

    UPDATE Tickets
    SET    is_used = 1, checked_in_at = SYSTIMESTAMP, checked_in_by = v_vol_user_id
    WHERE  ticket_id = v_ticket_id;

    UPDATE Bookings SET status = 'attended' WHERE event_id = v_event_id AND user_id = v_user_id;

    INSERT INTO Notifications (user_id, message, type)
    VALUES (v_user_id, 'Welcome! You have checked in to the event.', 'checkin');

    p_status := 'CHECKED_IN';
    COMMIT;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_status := 'ERROR: Invalid ticket code';
        ROLLBACK;
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END checkin_attendee;
/

-- ------------------------------------------------------------
--  4.15  CHECKOUT_ATTENDEE  (NEW)
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE checkout_attendee(
    p_ticket_code   IN  VARCHAR2,
    p_status        OUT VARCHAR2
)
AS
    v_ticket_id NUMBER;
    v_is_used   NUMBER;
BEGIN
    SELECT ticket_id, is_used INTO v_ticket_id, v_is_used
    FROM   Tickets WHERE ticket_code = p_ticket_code;

    IF v_is_used = 0 THEN
        p_status := 'ERROR: Ticket not checked in yet';
        RETURN;
    END IF;

    UPDATE Tickets SET checked_out_at = SYSTIMESTAMP WHERE ticket_id = v_ticket_id;

    p_status := 'CHECKED_OUT';
    COMMIT;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_status := 'ERROR: Invalid ticket code';
        ROLLBACK;
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END checkout_attendee;
/

-- ------------------------------------------------------------
--  4.16  POST_COMPANION_REQUEST
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE post_companion_request(
    p_event_id      IN  NUMBER,
    p_user_id       IN  NUMBER,
    p_message       IN  VARCHAR2,
    p_comp_id       OUT NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_existing  NUMBER;
    v_evstatus  VARCHAR2(20);
BEGIN
    SELECT status INTO v_evstatus FROM Events WHERE event_id = p_event_id;

    IF v_evstatus != 'published' THEN
        p_status := 'ERROR: Event not published';
        RETURN;
    END IF;

    SELECT COUNT(*) INTO v_existing
    FROM   CompanionRequests
    WHERE  event_id = p_event_id AND posted_by = p_user_id AND status = 'open';

    IF v_existing > 0 THEN
        p_status := 'ERROR: You already have an open companion request for this event';
        RETURN;
    END IF;

    INSERT INTO CompanionRequests (event_id, posted_by, message, status)
    VALUES (p_event_id, p_user_id, p_message, 'open')
    RETURNING companion_id INTO p_comp_id;

    p_status := 'POSTED';
    COMMIT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END post_companion_request;
/

-- ------------------------------------------------------------
--  4.17  MATCH_COMPANION
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE match_companion(
    p_companion_id  IN  NUMBER,
    p_responder_id  IN  NUMBER,
    p_status        OUT VARCHAR2
)
AS
    v_event_id  NUMBER;
    v_poster    NUMBER;
    v_cstatus   VARCHAR2(20);
BEGIN
    SELECT event_id, posted_by, status
    INTO   v_event_id, v_poster, v_cstatus
    FROM   CompanionRequests
    WHERE  companion_id = p_companion_id
    FOR UPDATE;

    IF v_cstatus != 'open' THEN
        p_status := 'ERROR: Request is no longer open';
        RETURN;
    END IF;

    IF v_poster = p_responder_id THEN
        p_status := 'ERROR: Cannot match your own request';
        RETURN;
    END IF;

    UPDATE CompanionRequests
    SET    matched_with = p_responder_id, status = 'matched'
    WHERE  companion_id = p_companion_id;

    INSERT INTO Notifications (user_id, message, type)
    VALUES (v_poster,
            'Someone wants to join you at event #' || v_event_id
            || '! Check your companion requests.', 'companion');

    p_status := 'MATCHED';
    COMMIT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_status := 'ERROR: ' || SQLERRM;
END match_companion;
/


-- ============================================================
--  SECTION 5: TRIGGERS
-- ============================================================

-- ------------------------------------------------------------
--  5.1  Prevent overbooking — safety net on Bookings insert
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_prevent_overbook
BEFORE INSERT ON Bookings
FOR EACH ROW
DECLARE
    v_avail NUMBER;
BEGIN
    SELECT available_seats INTO v_avail
    FROM   Events WHERE event_id = :NEW.event_id;

    IF v_avail < :NEW.seats_booked THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Not enough seats available for this event.');
    END IF;
END;
/

-- ------------------------------------------------------------
--  5.2  Auto-mark event completed if published past end time
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_event_status_check
BEFORE UPDATE OF status ON Events
FOR EACH ROW
BEGIN
    IF :NEW.status = 'published' AND :NEW.end_time < SYSTIMESTAMP THEN
        :NEW.status := 'completed';
    END IF;
END;
/

-- ------------------------------------------------------------
--  5.3  Validate invite on private event booking
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_validate_invite
BEFORE INSERT ON Bookings
FOR EACH ROW
DECLARE
    v_mode      VARCHAR2(20);
    v_uses      NUMBER;
    v_max       NUMBER;
    v_expiry    TIMESTAMP;
BEGIN
    SELECT participation_mode INTO v_mode
    FROM   Events WHERE event_id = :NEW.event_id;

    IF v_mode = 'private' THEN
        IF :NEW.invite_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20002,
                'Private event requires a valid invite.');
        END IF;

        SELECT uses_so_far, max_uses, expires_at
        INTO   v_uses, v_max, v_expiry
        FROM   Invites WHERE invite_id = :NEW.invite_id;

        IF v_uses >= v_max THEN
            RAISE_APPLICATION_ERROR(-20003,
                'Invite has reached its maximum usage limit.');
        END IF;

        IF v_expiry IS NOT NULL AND v_expiry < SYSTIMESTAMP THEN
            RAISE_APPLICATION_ERROR(-20004, 'Invite has expired.');
        END IF;
    END IF;
END;
/

-- ------------------------------------------------------------
--  5.4  Audit log on payment status change
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_payment_audit
AFTER UPDATE OF status ON Payments
FOR EACH ROW
BEGIN
    IF :OLD.status != :NEW.status THEN
        INSERT INTO PaymentAuditLog (payment_id, old_status, new_status)
        VALUES (:NEW.payment_id, :OLD.status, :NEW.status);
    END IF;
END;
/

-- ------------------------------------------------------------
--  5.5  Auto-close companions and expire waitlist on cancel
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_close_on_cancel
AFTER UPDATE OF status ON Events
FOR EACH ROW
BEGIN
    IF :NEW.status = 'cancelled' THEN
        UPDATE CompanionRequests
        SET    status = 'closed'
        WHERE  event_id = :NEW.event_id AND status = 'open';

        UPDATE Waitlist
        SET    status = 'expired'
        WHERE  event_id = :NEW.event_id AND status = 'waiting';

        UPDATE DateRequests
        SET    status = 'closed'
        WHERE  event_id = :NEW.event_id AND status = 'open';
    END IF;
END;
/

-- ------------------------------------------------------------
--  5.6  Dynamic price update after each booking  (NEW)
--       Logs price change to PriceHistory when price shifts
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_dynamic_price_log
AFTER UPDATE OF current_price ON Events
FOR EACH ROW
BEGIN
    IF :OLD.current_price != :NEW.current_price THEN
        INSERT INTO PriceHistory (event_id, old_price, new_price, occupancy_pct)
        VALUES (
            :NEW.event_id,
            :OLD.current_price,
            :NEW.current_price,
            -- FIX BUG 4: Guard against division by zero (belt-and-suspenders alongside CHECK constraint)
            ROUND(((:NEW.total_seats - :NEW.available_seats) / NULLIF(:NEW.total_seats, 0)) * 100, 2)
        );
    END IF;
END;
/

-- ------------------------------------------------------------
--  5.7  Free parking slot when booking is cancelled  (NEW)
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_free_parking_on_cancel
AFTER UPDATE OF status ON Bookings
FOR EACH ROW
BEGIN
    IF :NEW.status = 'cancelled' AND :OLD.status != 'cancelled' THEN
        UPDATE ParkingSlots SET is_available = 1
        WHERE  slot_id IN (
            SELECT slot_id FROM BookingParkingSlot
            WHERE  booking_id = :NEW.booking_id
        );
    END IF;
END;
/


-- ============================================================
--  SECTION 6: FUNCTIONS
-- ============================================================

CREATE OR REPLACE FUNCTION get_available_seats(p_event_id IN NUMBER)
RETURN NUMBER AS
    v_seats NUMBER;
BEGIN
    SELECT available_seats INTO v_seats
    FROM   Events WHERE event_id = p_event_id;
    RETURN v_seats;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN -1;
END;
/

CREATE OR REPLACE FUNCTION has_booked(p_user_id IN NUMBER, p_event_id IN NUMBER)
RETURN VARCHAR2 AS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   Bookings
    WHERE  user_id  = p_user_id
      AND  event_id = p_event_id
      AND  status   = 'confirmed';

    IF v_count > 0 THEN RETURN 'YES'; ELSE RETURN 'NO'; END IF;
END;
/

CREATE OR REPLACE FUNCTION get_waitlist_position(
    p_user_id   IN NUMBER,
    p_event_id  IN NUMBER
) RETURN NUMBER AS
    v_pos NUMBER;
BEGIN
    SELECT position INTO v_pos
    FROM   Waitlist
    WHERE  user_id  = p_user_id
      AND  event_id = p_event_id
      AND  status   = 'waiting';
    RETURN v_pos;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 0;
END;
/

-- NEW: Get current dynamic price for an event
CREATE OR REPLACE FUNCTION get_current_price(p_event_id IN NUMBER)
RETURN NUMBER AS
    v_price NUMBER;
BEGIN
    SELECT current_price INTO v_price FROM Events WHERE event_id = p_event_id;
    RETURN v_price;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN -1;
END;
/

-- NEW: Count available parking slots for an event
CREATE OR REPLACE FUNCTION get_available_parking(p_event_id IN NUMBER)
RETURN NUMBER AS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   ParkingSlots
    WHERE  event_id = p_event_id AND is_available = 1;
    RETURN v_count;
END;
/


-- ============================================================
--  SECTION 7: ANALYTICAL QUERIES
-- ============================================================

-- 7.1  Top 5 most booked events this month
SELECT
    e.event_id,
    e.title,
    COUNT(b.booking_id)     AS total_bookings,
    NVL(SUM(p.amount), 0)   AS revenue
FROM Events e
JOIN Bookings b ON b.event_id = e.event_id AND b.status IN ('confirmed','attended')
LEFT JOIN Payments p ON p.booking_id = b.booking_id AND p.status = 'completed'
WHERE e.event_date >= TRUNC(SYSDATE, 'MM')
GROUP BY e.event_id, e.title
ORDER BY total_bookings DESC
FETCH FIRST 5 ROWS ONLY;

-- 7.2  District-level engagement report
SELECT
    d.name                          AS district,
    COUNT(DISTINCT e.event_id)      AS total_events,
    COUNT(DISTINCT b.booking_id)    AS total_bookings,
    COUNT(DISTINCT u.user_id)       AS active_users
FROM Districts d
LEFT JOIN Events   e ON e.district_id = d.district_id AND e.status = 'published'
LEFT JOIN Bookings b ON b.event_id    = e.event_id    AND b.status IN ('confirmed','attended')
LEFT JOIN Users    u ON u.district_id = d.district_id
GROUP BY d.name
ORDER BY total_bookings DESC;

-- 7.3  Waitlist depth per event
SELECT
    e.event_id,
    e.title,
    e.available_seats,
    COUNT(w.waitlist_id)    AS waitlist_depth
FROM Events e
JOIN Waitlist w ON w.event_id = e.event_id AND w.status = 'waiting'
GROUP BY e.event_id, e.title, e.available_seats
ORDER BY waitlist_depth DESC;

-- 7.4  Personalised event feed for a user (interest-based)
SELECT DISTINCT
    e.event_id,
    e.title,
    e.event_date,
    e.participation_mode,
    e.current_price,
    e.available_seats,
    d.name  AS district
FROM Events e
JOIN EventTags     et  ON et.event_id    = e.event_id
JOIN UserInterests ui  ON ui.interest_id = et.interest_id AND ui.user_id = :user_id
JOIN Users         u   ON u.user_id      = :user_id
LEFT JOIN Districts d  ON d.district_id  = e.district_id
WHERE e.status     = 'published'
  AND e.event_date >= SYSDATE
  AND (e.visibility = 'global' OR e.district_id = u.district_id)
  AND e.event_id NOT IN (
        SELECT event_id FROM Bookings WHERE user_id = :user_id
  )
ORDER BY e.event_date ASC;

-- 7.5  Host revenue report
SELECT
    e.event_id,
    e.title,
    e.event_date,
    COUNT(b.booking_id)                                     AS confirmed_bookings,
    NVL(SUM(p.amount), 0)                                   AS gross_revenue,
    e.total_seats,
    ROUND((COUNT(b.booking_id) / e.total_seats) * 100, 2)  AS occupancy_pct
FROM Events e
LEFT JOIN Bookings b ON b.event_id    = e.event_id    AND b.status IN ('confirmed','attended')
LEFT JOIN Payments p ON p.booking_id  = b.booking_id  AND p.status = 'completed'
WHERE e.host_id = :host_id
GROUP BY e.event_id, e.title, e.event_date, e.total_seats
ORDER BY e.event_date DESC;

-- 7.6  Open companion requests for an event
SELECT
    cr.companion_id,
    u.username,
    cr.message,
    cr.created_at
FROM CompanionRequests cr
JOIN Users u ON u.user_id = cr.posted_by
WHERE cr.event_id = :event_id
  AND cr.status   = 'open'
ORDER BY cr.created_at ASC;

-- 7.7  Pending approval queue for a host
SELECT
    er.request_id,
    u.username,
    u.full_name,
    e.title         AS event_title,
    er.message,
    er.created_at
FROM EventRequests er
JOIN Users  u ON u.user_id  = er.user_id
JOIN Events e ON e.event_id = er.event_id
WHERE e.host_id  = :host_id
  AND er.status  = 'pending'
ORDER BY er.created_at ASC;

-- 7.8  Category popularity
SELECT
    c.name              AS category,
    COUNT(e.event_id)   AS total_events,
    COUNT(b.booking_id) AS total_bookings
FROM Categories c
LEFT JOIN Events   e ON e.category_id = c.category_id
LEFT JOIN Bookings b ON b.event_id    = e.event_id AND b.status IN ('confirmed','attended')
GROUP BY c.name
ORDER BY total_bookings DESC;

-- 7.9  No-show users (booked, event completed, ticket never scanned)
SELECT
    u.user_id,
    u.username,
    COUNT(b.booking_id) AS no_show_count
FROM Bookings b
JOIN Users  u ON u.user_id  = b.user_id
JOIN Events e ON e.event_id = b.event_id
WHERE b.status = 'confirmed'
  AND e.status = 'completed'
  AND NOT EXISTS (
        SELECT 1 FROM Tickets t
        WHERE t.booking_id = b.booking_id AND t.is_used = 1
  )
GROUP BY u.user_id, u.username
ORDER BY no_show_count DESC;

-- 7.10  Current waitlist position for all events a user is waiting on
SELECT
    w.event_id,
    e.title,
    w.position,
    w.joined_at
FROM Waitlist w
JOIN Events e ON e.event_id = w.event_id
WHERE w.user_id = :user_id AND w.status = 'waiting';

-- 7.11  NEW: Parking utilisation per event
SELECT
    e.event_id,
    e.title,
    COUNT(ps.slot_id)                               AS total_slots,
    SUM(CASE WHEN ps.is_available = 0 THEN 1 END)  AS slots_taken,
    SUM(CASE WHEN ps.is_available = 1 THEN 1 END)  AS slots_free,
    ROUND(SUM(CASE WHEN ps.is_available = 0 THEN 1 END)
          / COUNT(ps.slot_id) * 100, 2)            AS utilisation_pct
FROM Events e
JOIN ParkingSlots ps ON ps.event_id = e.event_id
GROUP BY e.event_id, e.title
ORDER BY utilisation_pct DESC;

-- 7.12  NEW: Food option popularity per event
SELECT
    e.title         AS event_title,
    fo.name         AS food_item,
    SUM(bfo.quantity) AS total_ordered,
    SUM(bfo.quantity * fo.price) AS food_revenue
FROM FoodOptions fo
JOIN BookingFoodOptions bfo ON bfo.food_id  = fo.food_id
JOIN Bookings           b   ON b.booking_id = bfo.booking_id
JOIN Events             e   ON e.event_id   = b.event_id
WHERE b.status IN ('confirmed','attended')
GROUP BY e.title, fo.name
ORDER BY e.title, total_ordered DESC;

-- 7.13  NEW: Dynamic pricing trend for an event
SELECT
    event_id,
    old_price,
    new_price,
    occupancy_pct,
    changed_at
FROM PriceHistory
WHERE event_id = :event_id
ORDER BY changed_at ASC;

-- 7.14  NEW: Active resale listings with demand comparison
SELECT
    tl.listing_id,
    e.title,
    e.event_date,
    e.current_price     AS face_price,
    tl.asking_price,
    ROUND((tl.asking_price - e.current_price) / e.current_price * 100, 2) AS premium_pct,
    u.username          AS seller
FROM TicketListings tl
JOIN Tickets  t  ON t.ticket_id  = tl.ticket_id
JOIN Bookings b  ON b.booking_id = t.booking_id
JOIN Events   e  ON e.event_id   = b.event_id
JOIN Users    u  ON u.user_id    = tl.listed_by
WHERE tl.status   = 'active'
  AND e.event_date >= SYSDATE
ORDER BY premium_pct DESC;

-- 7.15  NEW: Volunteer workload per event
SELECT
    v.volunteer_id,
    u.username,
    v.assigned_zone,
    COUNT(bv.id)    AS attendees_assigned
FROM Volunteers v
JOIN Users            u  ON u.user_id     = v.user_id
LEFT JOIN BookingVolunteer bv ON bv.volunteer_id = v.volunteer_id
WHERE v.event_id = :event_id
GROUP BY v.volunteer_id, u.username, v.assigned_zone
ORDER BY attendees_assigned DESC;

-- 7.16  NEW: Open date requests feed with applicant count
SELECT
    dr.date_req_id,
    dr.title,
    dr.preferred_date,
    u.username          AS posted_by,
    e.title             AS event_title,
    v.name              AS venue_name,
    COUNT(da.application_id) AS total_applicants
FROM DateRequests dr
JOIN Users u ON u.user_id = dr.posted_by
LEFT JOIN Events   e  ON e.event_id  = dr.event_id
LEFT JOIN Venues   v  ON v.venue_id  = dr.venue_id
LEFT JOIN DateApplications da ON da.date_req_id = dr.date_req_id
WHERE dr.status = 'open'
GROUP BY dr.date_req_id, dr.title, dr.preferred_date,
         u.username, e.title, v.name
ORDER BY dr.created_at DESC;


-- ============================================================
--  SECTION 8: SAMPLE DATA
-- ============================================================

INSERT INTO Districts (name, state) VALUES ('Amritsar',   'Punjab');
INSERT INTO Districts (name, state) VALUES ('Ludhiana',   'Punjab');
INSERT INTO Districts (name, state) VALUES ('Chandigarh', 'Punjab');
INSERT INTO Districts (name, state) VALUES ('Patiala',    'Punjab');

INSERT INTO Interests (name) VALUES ('Music');
INSERT INTO Interests (name) VALUES ('Art');
INSERT INTO Interests (name) VALUES ('Food');
INSERT INTO Interests (name) VALUES ('Travel');
INSERT INTO Interests (name) VALUES ('Sports');
INSERT INTO Interests (name) VALUES ('Technology');
INSERT INTO Interests (name) VALUES ('Community');

INSERT INTO Categories (name, description) VALUES ('Concert',       'Live music performances');
INSERT INTO Categories (name, description) VALUES ('Exhibition',    'Art and cultural exhibitions');
INSERT INTO Categories (name, description) VALUES ('Community',     'Community and social events');
INSERT INTO Categories (name, description) VALUES ('Sports',        'Sports events and tournaments');
INSERT INTO Categories (name, description) VALUES ('Meetup',        'Professional and interest-based meetups');
INSERT INTO Categories (name, description) VALUES ('Bhandara',      'Community food and religious gatherings');
INSERT INTO Categories (name, description) VALUES ('Blood Donation','Blood donation camps');
INSERT INTO Categories (name, description) VALUES ('Inauguration',  'Shop or venue inaugurations');
INSERT INTO Categories (name, description) VALUES ('Group Trip',    'Organised group travel');
INSERT INTO Categories (name, description) VALUES ('Party',         'Private and semi-private parties');

-- Users (1 admin, 2 hosts, 3 regular users)
INSERT INTO Users (username, email, password_hash, full_name, district_id, role)
VALUES ('admin_es',    'admin@eventsphere.com',  'hashed_pw_0', 'ES Admin',      3, 'admin');

INSERT INTO Users (username, email, password_hash, full_name, district_id, role)
VALUES ('arjun_host',  'arjun@example.com',      'hashed_pw_1', 'Arjun Singh',   1, 'host');

INSERT INTO Users (username, email, password_hash, full_name, district_id, role)
VALUES ('neha_host',   'neha@example.com',        'hashed_pw_2', 'Neha Kaur',     4, 'host');

INSERT INTO Users (username, email, password_hash, full_name, district_id, role)
VALUES ('priya_user',  'priya@example.com',       'hashed_pw_3', 'Priya Sharma',  1, 'user');

INSERT INTO Users (username, email, password_hash, full_name, district_id, role)
VALUES ('rahul_user',  'rahul@example.com',       'hashed_pw_4', 'Rahul Mehta',   2, 'user');

INSERT INTO Users (username, email, password_hash, full_name, district_id, role)
VALUES ('simran_user', 'simran@example.com',      'hashed_pw_5', 'Simran Bedi',   4, 'user');

-- Venues
INSERT INTO Venues (name, address, district_id, capacity, has_parking, total_parking)
VALUES ('Golden Temple Grounds', 'GT Road, Amritsar', 1, 5000, 1, 200);

INSERT INTO Venues (name, address, district_id, capacity, has_parking, total_parking)
VALUES ('Ranjit Hall', 'Mall Road, Amritsar', 1, 500, 1, 50);

INSERT INTO Venues (name, address, district_id, capacity, has_parking, total_parking)
VALUES ('Patiala Heritage Ground', 'Baradari, Patiala', 4, 2000, 1, 100);

-- Events
INSERT INTO Events (
    host_id, venue_id, category_id, district_id,
    title, description, event_date,
    start_time, end_time,
    total_seats, available_seats, base_price, current_price,
    dynamic_pricing, participation_mode, visibility, status,
    has_food_options, has_parking, has_volunteers
) VALUES (
    2, 1, 1, 1,
    'Amritsar Music Festival 2025',
    'Annual music festival featuring local and national artists.',
    DATE '2025-12-15',
    TIMESTAMP '2025-12-15 17:00:00',
    TIMESTAMP '2025-12-15 23:00:00',
    5000, 5000, 499, 499,
    1, 'public', 'global', 'published',
    1, 1, 1
);

INSERT INTO Events (
    host_id, venue_id, category_id, district_id,
    title, description, event_date,
    start_time, end_time,
    total_seats, available_seats, base_price, current_price,
    dynamic_pricing, participation_mode, visibility, status,
    has_food_options, has_parking, has_volunteers
) VALUES (
    2, 2, 5, 1,
    'Tech Meetup Amritsar',
    'Monthly meetup for developers and tech enthusiasts.',
    DATE '2025-11-20',
    TIMESTAMP '2025-11-20 18:00:00',
    TIMESTAMP '2025-11-20 21:00:00',
    100, 100, 0, 0,
    0, 'restricted', 'district', 'published',
    0, 0, 0
);

INSERT INTO Events (
    host_id, venue_id, category_id, district_id,
    title, description, event_date,
    start_time, end_time,
    total_seats, available_seats, base_price, current_price,
    dynamic_pricing, participation_mode, visibility, status,
    has_food_options, has_parking, has_volunteers
) VALUES (
    3, 3, 6, 4,
    'Patiala Bhandara — Gurpurab 2025',
    'Free community langar and bhandara for all. Come join us.',
    DATE '2025-11-05',
    TIMESTAMP '2025-11-05 09:00:00',
    TIMESTAMP '2025-11-05 18:00:00',
    2000, 2000, 0, 0,
    0, 'public', 'global', 'published',
    1, 1, 1
);

-- Parking slots for event 1 (Music Festival)
INSERT INTO ParkingSlots (event_id, zone, slot_number) VALUES (1, 'A', 'A-01');
INSERT INTO ParkingSlots (event_id, zone, slot_number) VALUES (1, 'A', 'A-02');
INSERT INTO ParkingSlots (event_id, zone, slot_number) VALUES (1, 'B', 'B-01');
INSERT INTO ParkingSlots (event_id, zone, slot_number) VALUES (1, 'B', 'B-02');

-- Food options for event 1
INSERT INTO FoodOptions (event_id, name, description, price)
VALUES (1, 'Veg Thali',   'Full vegetarian meal', 150);
INSERT INTO FoodOptions (event_id, name, description, price)
VALUES (1, 'Snack Pack',  'Samosa + chai combo',  80);
INSERT INTO FoodOptions (event_id, name, description, price)
VALUES (1, 'Water Bottle','500ml mineral water',  20);

-- Food options for event 3 (Bhandara — free)
INSERT INTO FoodOptions (event_id, name, description, price)
VALUES (3, 'Langar Meal', 'Free community meal', 0);

-- Volunteers for event 1
INSERT INTO Volunteers (event_id, user_id, assigned_zone, status)
VALUES (1, 5, 'Gate A', 'active');
INSERT INTO Volunteers (event_id, user_id, assigned_zone, status)
VALUES (1, 6, 'Gate B', 'active');

-- Volunteers for event 3
INSERT INTO Volunteers (event_id, user_id, assigned_zone, status)
VALUES (3, 5, 'Entry', 'active');

-- User interests
INSERT INTO UserInterests VALUES (4, 1);  -- Priya -> Music
INSERT INTO UserInterests VALUES (4, 6);  -- Priya -> Technology
INSERT INTO UserInterests VALUES (5, 1);  -- Rahul -> Music
INSERT INTO UserInterests VALUES (5, 5);  -- Rahul -> Sports
INSERT INTO UserInterests VALUES (6, 7);  -- Simran -> Community
INSERT INTO UserInterests VALUES (6, 3);  -- Simran -> Food

-- Event tags
INSERT INTO EventTags VALUES (1, 1);  -- Music Festival -> Music
INSERT INTO EventTags VALUES (2, 6);  -- Tech Meetup -> Technology
INSERT INTO EventTags VALUES (3, 7);  -- Bhandara -> Community
INSERT INTO EventTags VALUES (3, 3);  -- Bhandara -> Food

COMMIT;


-- ============================================================
--  SECTION 9: DEMO / TEST SCRIPT
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_booking_id    NUMBER;
    v_status        VARCHAR2(200);
    v_invite_code   VARCHAR2(100);
    v_comp_id       NUMBER;
    v_req_id        NUMBER;
    v_app_id        NUMBER;
    v_listing_id    NUMBER;
    v_event_id      NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('  EventSphere — Full Demo Script     ');
    DBMS_OUTPUT.PUT_LINE('======================================');

    -- 1. User requests host role
    request_host_role(4, v_status);
    DBMS_OUTPUT.PUT_LINE('Priya requests host  : ' || v_status);

    -- 2. Admin approves host role
    approve_host_role(1, 4, 'approve', v_status);
    DBMS_OUTPUT.PUT_LINE('Admin approves Priya : ' || v_status);

    -- 3. Priya creates an event
    create_event(
        p_host_id     => 4,
        p_title       => 'Patiala Art Walk',
        p_description => 'Evening art walk through old city.',
        p_venue_id    => 3,
        p_category_id => 2,
        p_district_id => 4,
        p_event_date  => DATE '2025-12-20',
        p_start_time  => TIMESTAMP '2025-12-20 17:00:00',
        p_end_time    => TIMESTAMP '2025-12-20 21:00:00',
        p_total_seats => 50,
        p_price       => 200,
        p_mode        => 'public',
        p_visibility  => 'district',
        p_dynamic     => 1,
        p_food        => 0,
        p_parking     => 0,
        p_volunteers  => 0,
        p_event_id    => v_event_id,
        p_status      => v_status
    );
    DBMS_OUTPUT.PUT_LINE('Priya creates event  : ' || v_status || ' | event_id=' || v_event_id);

    -- 4. Publish the event
    publish_event(v_event_id, 4, v_status);
    DBMS_OUTPUT.PUT_LINE('Publish event        : ' || v_status);

    -- 5. Book public Music Festival (user 4 + parking slot 1 + food 1)
    book_event(1, 4, 1, NULL, 1, 1, 1, v_booking_id, v_status);
    DBMS_OUTPUT.PUT_LINE('Priya books festival : ' || v_status || ' | booking=' || v_booking_id);

    -- 6. Book same event (user 5)
    book_event(1, 5, 1, NULL, 2, 2, 2, v_booking_id, v_status);
    DBMS_OUTPUT.PUT_LINE('Rahul books festival : ' || v_status);

    -- 7. Duplicate booking attempt
    book_event(1, 4, 1, NULL, NULL, NULL, 1, v_booking_id, v_status);
    DBMS_OUTPUT.PUT_LINE('Priya duplicate      : ' || v_status);

    -- 8. Post companion request
    post_companion_request(1, 6, 'Looking for someone to attend the festival with!',
                           v_comp_id, v_status);
    DBMS_OUTPUT.PUT_LINE('Companion posted     : ' || v_status || ' | id=' || v_comp_id);

    -- 9. Match companion
    match_companion(v_comp_id, 5, v_status);
    DBMS_OUTPUT.PUT_LINE('Companion matched    : ' || v_status);

    -- 10. Post date request
    post_date_request(6, 1, NULL, 'Looking for a date to the festival',
                      'I have one extra ticket, would love company!',
                      DATE '2025-12-15', v_req_id, v_status);
    DBMS_OUTPUT.PUT_LINE('Date request posted  : ' || v_status || ' | id=' || v_req_id);

    -- 11. Apply to date request
    apply_date_request(v_req_id, 5, 'I am also going, would love to go together!',
                       v_app_id, v_status);
    DBMS_OUTPUT.PUT_LINE('Date app submitted   : ' || v_status);

    -- 12. Select the match
    select_date_match(v_req_id, 6, v_app_id, v_status);
    DBMS_OUTPUT.PUT_LINE('Date matched         : ' || v_status);

    -- 13. Cancel Rahul's booking
    cancel_booking(v_booking_id, 5, 'Change of plans', v_status);
    DBMS_OUTPUT.PUT_LINE('Rahul cancels        : ' || v_status);

    -- 14. Utility checks
    DBMS_OUTPUT.PUT_LINE('Seats available(e1)  : ' || get_available_seats(1));
    DBMS_OUTPUT.PUT_LINE('Current price (e1)   : ' || get_current_price(1));
    DBMS_OUTPUT.PUT_LINE('Free parking  (e1)   : ' || get_available_parking(1));
    DBMS_OUTPUT.PUT_LINE('Priya booked e1?     : ' || has_booked(4, 1));
    DBMS_OUTPUT.PUT_LINE('Rahul booked e1?     : ' || has_booked(5, 1));

    DBMS_OUTPUT.PUT_LINE('======================================');
END;
/
