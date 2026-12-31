# EventSphere

**A complete database for booking events: tickets, changing prices, waitlists, resale and parking.**

![Oracle](https://img.shields.io/badge/Oracle-C74634?style=flat-square) ![PL/SQL](https://img.shields.io/badge/PL%2FSQL-C74634?style=flat-square)

## What happens when someone books

<p align="center"><img src="docs/diagrams/what-happens-when-someone-books.png" alt="What happens when someone books: User books, Seats left?, Price for current demand, Ticket, payment and parking, Waitlist, User cancels, Refund, Next in line gets the seat, Resell the ticket" width="784"></p>

## Core tables

<p align="center"><img src="docs/diagrams/core-tables.png" alt="Core tables: " width="784"></p>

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
