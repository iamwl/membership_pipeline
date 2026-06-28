# E-Commerce Database - PostgreSQL with Pre-loaded Schema
FROM postgres:16-alpine

# Set environment variables
ENV POSTGRES_DB=ecommerce_db
ENV POSTGRES_USER=ecommerce_user
ENV POSTGRES_PASSWORD=ecommerce_pass

# Create directory for initialization scripts
RUN mkdir -p /docker-entrypoint-initdb.d

# Copy SQL scripts (they will be executed in alphabetical order)
COPY sql/01_create_tables.sql /docker-entrypoint-initdb.d/
COPY sql/02_load_reference_data.sql /docker-entrypoint-initdb.d/
COPY sql/03_load_members.sql /docker-entrypoint-initdb.d/
COPY sql/04_create_roles.sql /docker-entrypoint-initdb.d/
COPY sql/05_create_users.sql /docker-entrypoint-initdb.d/
COPY sql/06_test_permissions.sql /docker-entrypoint-initdb.d/

# Expose PostgreSQL port
EXPOSE 5432

# The postgres image automatically runs scripts in /docker-entrypoint-initdb.d/
# on first container startup
# Note: To regenerate 03_load_members.sql from updated CSV, run:
#       python sql/load_members_from_csv.py
