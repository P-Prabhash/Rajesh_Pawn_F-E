
# Stage 1: Build Flutter Web
FROM ghcr.io/cirruslabs/flutter:stable AS builder

WORKDIR /app

# Copy project files
COPY . .

# Install dependencies
RUN flutter pub get

# Build Flutter Web
RUN flutter build web --release

# Stage 2: Nginx
FROM nginx:alpine

# Remove default Nginx configuration
RUN rm -f /etc/nginx/conf.d/default.conf

# Copy Flutter Web build
COPY --from=builder /app/build/web/ /usr/share/nginx/html/

# Copy Nginx configuration
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
