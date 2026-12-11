#!/bin/bash
# End-to-end RLS test against the live project, using the three dev test users.
K=sb_publishable_SnI8DimvIwiCoW918IP1DA_oH8gSLNF; U=https://wdvwhtidcwanttvasaav.supabase.co
tok(){ curl -s -X POST "$U/auth/v1/otp" -H "apikey: $K" -H "Content-Type: application/json" -d "{\"phone\":\"+96650000000$1\"}" >/dev/null; curl -s -X POST "$U/auth/v1/verify" -H "apikey: $K" -H "Content-Type: application/json" -d "{\"phone\":\"+96650000000$1\",\"token\":\"123456\",\"type\":\"sms\"}" | jq -r .access_token; }
P=$(tok 1); D=$(tok 2); A=$(tok 3)
g(){ curl -s "$U/rest/v1/$2" -H "apikey: $K" -H "Authorization: Bearer $1"; }
echo "parent students:  $(g $P 'students?select=full_name' | jq -c .)"
echo "parent routes:    $(g $P 'routes?select=name' | jq -c .)"
echo "parent stops:     $(g $P 'route_stops?select=name' | jq -c 'map(.)|length')"
echo "parent live:      $(g $P 'trip_live?select=speed_mps' | jq -c .)"
echo "driver routes:    $(g $D 'routes?select=name' | jq -c .)"
TR=$(g $D 'trips?select=id' | jq -r '.[0].id')
echo "driver update:    $(curl -s -X PATCH "$U/rest/v1/trip_live?trip_id=eq.$TR" -H "apikey: $K" -H "Authorization: Bearer $D" -H "Content-Type: application/json" -H 'Prefer: return=representation' -d '{"location":"SRID=4326;POINT(46.6485 24.8115)","speed_mps":7,"updated_at":"now()"}' | jq -c 'map(.speed_mps)')"
echo "parent sees:      $(g $P 'trip_live?select=speed_mps,updated_at' | jq -c .)"
echo "parent write (should change nothing): $(curl -s -X PATCH "$U/rest/v1/trip_live?trip_id=eq.$TR" -H "apikey: $K" -H "Authorization: Bearer $P" -H "Content-Type: application/json" -H 'Prefer: return=representation' -d '{"speed_mps":99}' | jq -c .)"
echo "admin trips:      $(g $A 'trips?select=status' | jq -c .)"
echo "anon students:    $(curl -s "$U/rest/v1/students" -H "apikey: $K" | jq -c .code)"
