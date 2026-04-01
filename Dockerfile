# Build stage
FROM node:22-alpine AS frontend-builder

# Install pnpm
RUN corepack enable && corepack prepare pnpm@10.28.0 --activate

WORKDIR /app

# Copy frontend package files
COPY internal/frontend/package.json internal/frontend/pnpm-lock.yaml ./internal/frontend/

# Install dependencies
WORKDIR /app/internal/frontend
RUN pnpm install --frozen-lockfile

# Copy frontend source and build (outputs to ../static/dist)
COPY internal/frontend/ ./

# Create the output directory and build
RUN mkdir -p ../static && pnpm run build

# Go build stage
FROM golang:1.26-alpine AS go-builder

RUN apk add --no-cache git

WORKDIR /app

# Copy go mod files
COPY go.mod go.sum ./
RUN go mod download

# Copy source code
COPY . .

# Copy built frontend from previous stage (vite outputs to internal/static/dist)
COPY --from=frontend-builder /app/internal/static/dist /app/internal/static/dist

# Build the Go binary
ARG COMMIT=unknown
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w -X github.com/k1LoW/mo/version.Revision=${COMMIT}" -trimpath -o mo .

# Final stage
FROM alpine:latest

RUN apk add --no-cache ca-certificates

WORKDIR /app

# Copy binary from builder
COPY --from=go-builder /app/mo /app/mo

# Create a directory for markdown files with a sample README
RUN mkdir -p /data
RUN echo '# Welcome to Mark\n\nYour markdown viewer is running!\n\n## How to use\n\nAdd markdown files to view them here.' > /data/README.md

EXPOSE 6275

# Run with remote access enabled, bind to 0.0.0.0 for container access, foreground mode
ENTRYPOINT ["/app/mo", "--foreground", "--dangerously-allow-remote-access", "-b", "0.0.0.0", "-p", "6275", "/data"]
