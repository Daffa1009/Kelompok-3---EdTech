#!/usr/bin/env bash
set -e

php artisan migrate --force
php artisan ajarin:ensure-admin

exec php artisan serve --host=0.0.0.0 --port="${PORT:-8000}"
