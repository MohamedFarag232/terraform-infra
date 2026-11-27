# ==============================================================================
# CloudFront + S3 Frontend - Apex Inventory
# ==============================================================================

# ------------------------------------------------------------------------------
# Frontend S3 Bucket
# ------------------------------------------------------------------------------

resource "random_id" "frontend_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "frontend" {
  bucket        = "${var.name_prefix}-frontend-${random_id.frontend_suffix.hex}"
  force_destroy = var.force_destroy

  tags = {
    Name    = "${var.name_prefix}-frontend"
    Purpose = "spa-frontend"
  }
}

resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_ownership_controls" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  depends_on = [aws_s3_bucket_versioning.frontend]

  rule {
    id     = "expire-noncurrent-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  rule {
    id     = "abort-incomplete-uploads"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# ------------------------------------------------------------------------------
# CloudFront OAC
# ------------------------------------------------------------------------------

resource "aws_cloudfront_origin_access_control" "frontend" {
  name                              = "${var.name_prefix}-frontend-oac"
  description                       = "OAC for Apex Inventory frontend S3 bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# ------------------------------------------------------------------------------
# S3 Bucket Policy for CloudFront OAC
# ------------------------------------------------------------------------------

resource "aws_s3_bucket_policy" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontServicePrincipal"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.frontend.arn}/*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.main.arn
          }
        }
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.frontend]
}

# ------------------------------------------------------------------------------
# CloudFront Function - SPA Rewrite (S3 Behavior Only)
# ------------------------------------------------------------------------------

resource "aws_cloudfront_function" "spa_rewrite" {
  name    = "${replace(var.name_prefix, "-", "_")}_spa_rewrite"
  runtime = "cloudfront-js-2.0"
  comment = "Rewrite extensionless paths to /index.html for React SPA"
  publish = true

  code = <<-JSEOF
function handler(event) {
  var request = event.request;
  var uri = request.uri;

  if (uri.match(/\.[a-zA-Z0-9]{2,6}$/)) {
    return request;
  }

  request.uri = '/index.html';
  return request;
}
JSEOF
}

# ------------------------------------------------------------------------------
# Origin Request Policy for APIs (Restrictive Allowlist)
# ------------------------------------------------------------------------------

resource "aws_cloudfront_origin_request_policy" "api_forward" {
  name    = "${var.name_prefix}-api-origin-request-policy"
  comment = "Forward Authorization, X-Branch-Id, Content-Type, and query strings without Host"

  cookies_config {
    cookie_behavior = "none"
  }

  headers_config {
    header_behavior = "whitelist"
    headers {
      items = [
        "Authorization",
        "X-Branch-Id",
        "Content-Type",
        "Accept",
        "Origin",
        "Access-Control-Request-Method",
        "Access-Control-Request-Headers"
      ]
    }
  }

  query_strings_config {
    query_string_behavior = "all"
  }
}

# ------------------------------------------------------------------------------
# CloudFront Distribution
# ------------------------------------------------------------------------------

resource "aws_cloudfront_distribution" "main" {
  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"
  comment             = "Apex Inventory CDN - ${var.name_prefix}"
  price_class         = var.price_class
  aliases             = var.custom_domain != "" ? [var.custom_domain] : []

  # Origin 1: S3 Frontend
  origin {
    domain_name              = aws_s3_bucket.frontend.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.frontend.id
    origin_id                = "s3-frontend"
  }

  # Origin 2: Inventory ALB (HTTPS-only in production, authenticated with X-Origin-Verify)
  origin {
    domain_name = var.alb_origin_domain != "" ? var.alb_origin_domain : var.alb_dns_name
    origin_id   = "alb-inventory"

    custom_header {
      name  = "X-Origin-Verify"
      value = var.origin_verify_secret
    }

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = var.environment == "production" || var.acm_certificate_arn != "" ? "https-only" : "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  # Origin 3: Notification API Gateway
  dynamic "origin" {
    for_each = var.api_gateway_endpoint != "" ? [1] : []
    content {
      domain_name = replace(replace(var.api_gateway_endpoint, "https://", ""), "/", "")
      origin_id   = "apigw-notifications"

      custom_origin_config {
        http_port              = 80
        https_port             = 443
        origin_protocol_policy = "https-only"
        origin_ssl_protocols   = ["TLSv1.2"]
      }
    }
  }

  # Default behavior: S3 (React SPA)
  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD", "OPTIONS"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = "s3-frontend"

    cache_policy_id = data.aws_cloudfront_cache_policy.caching_optimized.id

    viewer_protocol_policy = "redirect-to-https"
    compress               = true

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.spa_rewrite.arn
    }
  }

  # Behavior: /api/v1/* -> ALB (Inventory Service)
  ordered_cache_behavior {
    path_pattern     = "/api/v1/*"
    allowed_methods  = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = "alb-inventory"

    cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
    origin_request_policy_id = aws_cloudfront_origin_request_policy.api_forward.id

    viewer_protocol_policy = "redirect-to-https"
    compress               = true
  }

  # Behavior: /api/notifications* -> API Gateway
  dynamic "ordered_cache_behavior" {
    for_each = var.api_gateway_endpoint != "" ? [1] : []
    content {
      path_pattern     = "/api/notifications*"
      allowed_methods  = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
      cached_methods   = ["GET", "HEAD"]
      target_origin_id = "apigw-notifications"

      cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
      origin_request_policy_id = aws_cloudfront_origin_request_policy.api_forward.id

      viewer_protocol_policy = "redirect-to-https"
      compress               = true
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = var.cloudfront_acm_certificate_arn == ""
    acm_certificate_arn            = var.cloudfront_acm_certificate_arn != "" ? var.cloudfront_acm_certificate_arn : null
    ssl_support_method             = var.cloudfront_acm_certificate_arn != "" ? "sni-only" : null
    minimum_protocol_version       = var.cloudfront_acm_certificate_arn != "" ? "TLSv1.2_2021" : "TLSv1"
  }

  tags = {
    Name = "${var.name_prefix}-cloudfront"
  }

  lifecycle {
    precondition {
      condition     = var.environment != "production" || (var.alb_origin_domain != "" && var.acm_certificate_arn != "")
      error_message = "Production CloudFront requires alb_origin_domain and matching acm_certificate_arn for HTTPS-only ALB origin."
    }
    precondition {
      condition     = var.custom_domain == "" || var.cloudfront_acm_certificate_arn != ""
      error_message = "custom_domain requires a matching cloudfront_acm_certificate_arn in us-east-1."
    }
  }
}

# ------------------------------------------------------------------------------
# Managed Cache Policies
# ------------------------------------------------------------------------------

data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_cache_policy" "caching_disabled" {
  name = "Managed-CachingDisabled"
}
