// Package main serves the local PostgreSQL inventory lab.
package main

import (
	"database/sql"
	"encoding/json"
	"errors"
	"log"
	"net/http"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/stdlib"
)

const dsn = "postgresql://shop@127.0.0.1:55432/shop_go?sslmode=disable"

type Item struct {
	ID       int    `json:"id"`
	Name     string `json:"name"`
	Quantity int    `json:"quantity"`
	Stock    string `json:"stock"`
}

func stock(quantity int) string {
	switch {
	case quantity == 0:
		return "empty"
	case quantity < 5:
		return "low"
	default:
		return "ready"
	}
}

func reply(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(body); err != nil {
		log.Print(err)
	}
}

func handler(db *sql.DB) http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", func(w http.ResponseWriter, r *http.Request) {
		var name string
		if err := db.QueryRowContext(r.Context(), "SELECT current_database()").Scan(&name); err != nil {
			http.Error(w, "Database unavailable", http.StatusServiceUnavailable)
			return
		}
		label, ok := os.LookupEnv("SHOP_LABEL")
		if !ok {
			label = "local"
		}
		reply(w, 200, map[string]string{"database": name, "label": label})
	})
	mux.HandleFunc("/items/{id}", func(w http.ResponseWriter, r *http.Request) {
		id, err := strconv.Atoi(r.PathValue("id"))
		if err != nil || id < 1 || id > 2147483647 {
			http.Error(w, "Invalid id", http.StatusUnprocessableEntity)
			return
		}
		item := Item{ID: id}
		status := 200
		switch r.Method {
		case "PUT", "POST":
			var input struct {
				Name     string `json:"name"`
				Quantity *int   `json:"quantity"`
			}
			if json.NewDecoder(r.Body).Decode(&input) != nil || strings.TrimSpace(input.Name) == "" || input.Quantity == nil || *input.Quantity < 0 || *input.Quantity > 2147483647 {
				http.Error(w, "Invalid input", http.StatusUnprocessableEntity)
				return
			}
			quantity := *input.Quantity
			label := stock(quantity)
			item.Name, item.Quantity, item.Stock = strings.TrimSpace(input.Name), quantity, label
			query := "INSERT INTO inventory (id,name,quantity) VALUES ($1,$2,$3)"
			if r.Method == "POST" {
				status = 201
				query += " ON CONFLICT (id) DO NOTHING"
			} else {
				query += " ON CONFLICT (id) DO UPDATE SET name=excluded.name,quantity=excluded.quantity"
			}
			err = db.QueryRowContext(r.Context(), query+" RETURNING id", id, item.Name, quantity).Scan(&item.ID)
			if errors.Is(err, sql.ErrNoRows) {
				http.Error(w, "Already exists", http.StatusConflict)
				return
			}
		case "GET":
			err = db.QueryRowContext(r.Context(), "SELECT name,quantity FROM inventory WHERE id=$1", id).Scan(&item.Name, &item.Quantity)
			if errors.Is(err, sql.ErrNoRows) {
				http.Error(w, "Not found", http.StatusNotFound)
				return
			}
			item.Stock = stock(item.Quantity)
		case "DELETE":
			_, err = db.ExecContext(r.Context(), "DELETE FROM inventory WHERE id=$1", id)
			if err == nil {
				w.WriteHeader(204)
				return
			}
		default:
			http.Error(w, "Method not allowed", http.StatusMethodNotAllowed)
			return
		}
		if err != nil {
			log.Print(err)
			http.Error(w, "Database unavailable", http.StatusServiceUnavailable)
			return
		}
		reply(w, status, item)
	})
	return mux
}

func main() {
	config, err := pgx.ParseConfig(dsn)
	if err != nil {
		log.Fatal(err)
	}
	password, ok := os.LookupEnv("SHOP_DB_PASSWORD")
	if !ok {
		password = "shop_local"
	}
	config.Password = password
	db := stdlib.OpenDB(*config)
	defer func() {
		if err := db.Close(); err != nil {
			log.Print(err)
		}
	}()
	server := &http.Server{Addr: "127.0.0.1:8091", Handler: handler(db), ReadHeaderTimeout: 5 * time.Second}
	log.Print(server.Addr)
	log.Print(server.ListenAndServe())
}
