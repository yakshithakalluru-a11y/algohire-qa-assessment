-- ==========================================
-- PART 5: SQL DATA VERIFICATION (POSTGRESQL)
-- Reference timestamp ("now"): 2026-03-01 00:00
-- ==========================================

-- 1. Every room with its number of confirmed bookings and total booked value (0 if none).
SELECT
  r.id AS room_id,
  r.room_number,
  r.room_type,
  COUNT(b.id) FILTER (WHERE LOWER(b.status) = 'confirmed') AS confirmed_bookings,
  COALESCE(SUM(b.totalprice) FILTER (WHERE LOWER(b.status) = 'confirmed'), 0) AS total_booked_value
FROM rooms r
LEFT JOIN bookings b ON r.id = b.room_id
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;

-- 2. Guests with more than one booking using GROUP BY and HAVING.
SELECT
  g.id AS guest_id,
  g.firstname,
  g.lastname,
  g.email,
  COUNT(b.id) AS booking_count
FROM guests g
JOIN bookings b ON g.id = b.guest_id
GROUP BY g.id, g.firstname, g.lastname, g.email
HAVING COUNT(b.id) > 1
ORDER BY g.id;

-- 3. Rooms free for every night from 2026-03-12 to morning of 2026-03-14 (checkout frees the room that day).
SELECT
  r.id AS room_id,
  r.room_number,
  r.room_type
FROM rooms r
WHERE NOT EXISTS (
  SELECT 1
  FROM bookings b
  WHERE b.room_id = r.id
    AND LOWER(b.status) <> 'cancelled'
    AND b.checkin < DATE '2026-03-14'
    AND b.checkout > DATE '2026-03-12'
)
ORDER BY r.id;

-- 4. Nights booked per room in March 2026 for non-cancelled bookings.
SELECT
  r.id AS room_id,
  r.room_number,
  r.room_type,
  COALESCE(SUM(
    GREATEST(
      0,
      (LEAST(b.checkout, DATE '2026-04-01') - GREATEST(b.checkin, DATE '2026-03-01'))
    )
  ) FILTER (WHERE LOWER(b.status) <> 'cancelled' AND b.checkout > b.checkin), 0) AS march_2026_nights
FROM rooms r
LEFT JOIN bookings b ON r.id = b.room_id
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;

-- 5. Data Audit: Bookings with checkout on or before checkin date.
SELECT id, room_id, guest_id, checkin, checkout, totalprice, status
FROM bookings
WHERE checkout <= checkin
ORDER BY id;

-- 6. Data Audit: Orphan foreign keys across bookings, payments, and messages.
SELECT 'booking_missing_room' AS issue, b.id AS record_id, b.room_id AS ref_id
FROM bookings b LEFT JOIN rooms r ON b.room_id = r.id WHERE r.id IS NULL
UNION ALL
SELECT 'booking_missing_guest', b.id, b.guest_id
FROM bookings b LEFT JOIN guests g ON b.guest_id = g.id WHERE g.id IS NULL
UNION ALL
SELECT 'payment_missing_booking', p.id, p.booking_id
FROM payments p LEFT JOIN bookings b ON p.booking_id = b.id WHERE b.id IS NULL
UNION ALL
SELECT 'message_missing_guest', m.id, m.guest_id
FROM messages m LEFT JOIN guests g ON m.guest_id = g.id WHERE g.id IS NULL;

-- 7. Data Audit: Non-lowercase booking status values.
SELECT id, status FROM bookings WHERE status <> LOWER(status);

-- 8. Data Audit: Rooms with NULL or non-positive price_per_night.
SELECT id, room_number, price_per_night FROM rooms WHERE price_per_night IS NULL OR price_per_night <= 0;

-- 9. Data Audit: Guests with invalid email format.
SELECT id, email FROM guests WHERE email NOT LIKE '%@%.%';