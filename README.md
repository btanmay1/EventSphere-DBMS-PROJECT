# EventSphere

**A complete database for booking events: tickets, changing prices, waitlists, resale and parking.**

![Oracle](https://img.shields.io/badge/Oracle-C74634?style=flat-square) ![PL/SQL](https://img.shields.io/badge/PL%2FSQL-C74634?style=flat-square)

## What happens when someone books

```mermaid
flowchart LR
    U([User books]) --> S{Seats left?}
    S -->|yes| P[Price for<br/>current demand]
    P --> T[Ticket, payment<br/>and parking]
    S -->|no| W[Waitlist]
    T --> C[User cancels]
    C --> R[Refund]
    C --> N[Next in line<br/>gets the seat]
    W --> N
    T --> X[Resell the ticket]
```

## Core tables

```mermaid
erDiagram
    USERS ||--o{ BOOKINGS : makes
    EVENTS ||--o{ BOOKINGS : receives
    VENUES ||--o{ EVENTS : hosts
    BOOKINGS ||--o{ TICKETS : contains
    BOOKINGS ||--o{ PAYMENTS : "paid by"
    TICKETS ||--o{ TICKET_LISTINGS : "resold as"
    EVENTS ||--o{ WAITLIST : has
    EVENTS ||--o{ PRICE_HISTORY : logs
```

## Inside one SQL file

| 28 tables | 17 procedures | 7 triggers | 8 views | 5 functions |
|:-:|:-:|:-:|:-:|:-:|
| with sample data | book, cancel, resell, check in | stop overbooking, log prices | ready-made reports | seats left, current price |

## Run it

Needs Oracle Database 12c or later.

```sql
SET SERVEROUTPUT ON
@eventsphere_complete.sql
```
