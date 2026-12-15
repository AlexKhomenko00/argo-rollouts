package main

import (
	"fmt"
	"log"
	"math/rand"
	"net/http"
	"strconv"
	"time"

	"github.com/prometheus/client_golang/prometheus"
	"github.com/prometheus/client_golang/prometheus/promhttp"
)

var (
	version = "dev"
	mode    = "good"
)

const badErrorRate = 0.3

var (
	requests = prometheus.NewCounterVec(
		prometheus.CounterOpts{
			Name: "http_requests_total",
			Help: "Requests to /, by status code.",
		},
		[]string{"code"},
	)
	duration = prometheus.NewHistogram(
		prometheus.HistogramOpts{
			Name:    "http_request_duration_seconds",
			Help:    "Time spent handling requests to /.",
			Buckets: prometheus.DefBuckets,
		},
	)
)

func main() {
	prometheus.MustRegister(requests, duration)

	mux := http.NewServeMux()
	mux.HandleFunc("GET /{$}", root)
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		fmt.Fprintln(w, "ok")
	})
	mux.Handle("GET /metrics", promhttp.Handler())

	log.Printf("version=%s mode=%s listening on :8080", version, mode)
	log.Fatal(http.ListenAndServe(":8080", mux))
}

func root(w http.ResponseWriter, r *http.Request) {
	start := time.Now()
	code := http.StatusOK
	if mode == "bad" && rand.Float64() < badErrorRate {
		code = http.StatusInternalServerError
	}
	w.WriteHeader(code)
	if code == http.StatusOK {
		fmt.Fprintln(w, version)
	} else {
		fmt.Fprintln(w, "internal error")
	}
	requests.WithLabelValues(strconv.Itoa(code)).Inc()
	duration.Observe(time.Since(start).Seconds())
}
