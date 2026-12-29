-- Local demo credentials only. The applications run as a non-superuser.
CREATE ROLE shop LOGIN PASSWORD 'shop_local';
CREATE DATABASE shop_flask OWNER shop;
CREATE DATABASE shop_fastapi OWNER shop;
CREATE DATABASE shop_go OWNER shop;
CREATE DATABASE shop_dotnet OWNER shop;

\connect shop_flask
SET ROLE shop;
CREATE TABLE inventory (
    id integer PRIMARY KEY CHECK (id > 0),
    name text NOT NULL CHECK (btrim(name) <> ''),
    quantity integer NOT NULL CHECK (quantity >= 0)
);

\connect shop_fastapi
SET ROLE shop;
CREATE TABLE inventory (
    id integer PRIMARY KEY CHECK (id > 0),
    name text NOT NULL CHECK (btrim(name) <> ''),
    quantity integer NOT NULL CHECK (quantity >= 0)
);

\connect shop_go
SET ROLE shop;
CREATE TABLE inventory (
    id integer PRIMARY KEY CHECK (id > 0),
    name text NOT NULL CHECK (btrim(name) <> ''),
    quantity integer NOT NULL CHECK (quantity >= 0)
);

\connect shop_dotnet
SET ROLE shop;
CREATE TABLE inventory (
    id integer PRIMARY KEY CHECK (id > 0),
    name text NOT NULL CHECK (btrim(name) <> ''),
    quantity integer NOT NULL CHECK (quantity >= 0)
);
