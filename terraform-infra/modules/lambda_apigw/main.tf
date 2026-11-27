# ==============================================================================
# Lambda + API Gateway - Notification Service
# ==============================================================================

# ------------------------------------------------------------------------------
# Lambda Function
# ------------------------------------------------------------------------------

resource "aws_lambda_function" "notification" {
  function_name = "${var.name_prefix}-notification"
  description   = "Apex Inventory Notification Service"

  runtime     = var.lambda_runtime
  handler     = var.lambda_handler
  memory_size = var.lambda_memory
  timeout     = var.lambda_timeout

  filename         = var.lambda_zip_path != "" ? var.lambda_zip_path : null
  s3_bucket        = var.lambda_s3_bucket != "" ? var.lambda_s3_bucket : null
  s3_key           = var.lambda_s3_key != "" ? var.lambda_s3_key : null
  source_code_hash = var.lambda_zip_path != "" ? filebase64sha256(var.lambda_zip_path) : null

  role = var.lambda_role_arn

  vpc_config {
    subnet_ids         = var.private_app_subnet_ids
    security_group_ids = [var.lambda_sg_id]
  }

  environment {
    variables = merge(
      {
        NOTIFICATION_DB_HOST   = var.rds_address
        NOTIFICATION_DB_PORT   = tostring(var.rds_port)
        NOTIFICATION_DB_NAME   = "notification_db"
        NOTIFICATION_DB_USER   = "notification_app"
        NOTIFICATION_DB_SECRET = var.notification_db_secret_arn
        NODE_ENV               = var.environment
      },
      var.extra_environment_variables
    )
  }

  tags = {
    Name = "${var.name_prefix}-notification"
  }

  depends_on = [aws_cloudwatch_log_group.lambda]

  lifecycle {
    precondition {
      condition     = var.lambda_zip_path != "" || (var.lambda_s3_bucket != "" && var.lambda_s3_key != "")
      error_message = "Notification Lambda requires either lambda_zip_path or both lambda_s3_bucket and lambda_s3_key."
    }
  }
}

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.name_prefix}-notification"
  retention_in_days = var.log_retention_days

  tags = { Name = "${var.name_prefix}-lambda-logs" }
}

# ------------------------------------------------------------------------------
# API Gateway HTTP API v2
# ------------------------------------------------------------------------------

resource "aws_apigatewayv2_api" "notification" {
  name          = "${var.name_prefix}-notification-api"
  protocol_type = "HTTP"
  description   = "Apex Inventory Notification API"

  cors_configuration {
    allow_origins = var.cors_allowed_origins
    allow_methods = ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]
    allow_headers = ["Authorization", "Content-Type", "X-Branch-Id"]
    max_age       = 3600
  }

  tags = { Name = "${var.name_prefix}-notification-api" }

  lifecycle {
    precondition {
      condition     = var.environment != "production" || (length(var.cors_allowed_origins) > 0 && !contains(var.cors_allowed_origins, "*"))
      error_message = "Production API Gateway requires explicit trusted cors_allowed_origins without '*'."
    }
  }
}

resource "aws_apigatewayv2_integration" "lambda" {
  api_id                 = aws_apigatewayv2_api.notification.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.notification.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "default" {
  api_id    = aws_apigatewayv2_api.notification.id
  route_key = "$default"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"

  authorization_type = var.environment == "production" || var.jwt_issuer != "" ? "JWT" : "NONE"
  authorizer_id      = var.environment == "production" || var.jwt_issuer != "" ? aws_apigatewayv2_authorizer.jwt[0].id : null
}

resource "aws_apigatewayv2_route" "get_notifications" {
  api_id    = aws_apigatewayv2_api.notification.id
  route_key = "GET /api/notifications"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"

  authorization_type = var.environment == "production" || var.jwt_issuer != "" ? "JWT" : "NONE"
  authorizer_id      = var.environment == "production" || var.jwt_issuer != "" ? aws_apigatewayv2_authorizer.jwt[0].id : null
}

resource "aws_apigatewayv2_route" "get_notification_by_id" {
  api_id    = aws_apigatewayv2_api.notification.id
  route_key = "GET /api/notifications/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"

  authorization_type = var.environment == "production" || var.jwt_issuer != "" ? "JWT" : "NONE"
  authorizer_id      = var.environment == "production" || var.jwt_issuer != "" ? aws_apigatewayv2_authorizer.jwt[0].id : null
}

resource "aws_apigatewayv2_route" "post_notifications" {
  api_id    = aws_apigatewayv2_api.notification.id
  route_key = "POST /api/notifications"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"

  authorization_type = var.environment == "production" || var.jwt_issuer != "" ? "JWT" : "NONE"
  authorizer_id      = var.environment == "production" || var.jwt_issuer != "" ? aws_apigatewayv2_authorizer.jwt[0].id : null
}

resource "aws_apigatewayv2_route" "patch_notification" {
  api_id    = aws_apigatewayv2_api.notification.id
  route_key = "PATCH /api/notifications/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"

  authorization_type = var.environment == "production" || var.jwt_issuer != "" ? "JWT" : "NONE"
  authorizer_id      = var.environment == "production" || var.jwt_issuer != "" ? aws_apigatewayv2_authorizer.jwt[0].id : null
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.notification.id
  name        = "$default"
  auto_deploy = true

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.apigw.arn
    format = jsonencode({
      requestId      = "$context.requestId"
      ip             = "$context.identity.sourceIp"
      requestTime    = "$context.requestTime"
      httpMethod     = "$context.httpMethod"
      routeKey       = "$context.routeKey"
      status         = "$context.status"
      protocol       = "$context.protocol"
      responseLength = "$context.responseLength"
    })
  }
}

resource "aws_cloudwatch_log_group" "apigw" {
  name              = "/aws/apigateway/${var.name_prefix}-notification"
  retention_in_days = var.log_retention_days

  tags = { Name = "${var.name_prefix}-apigw-logs" }
}

resource "aws_apigatewayv2_authorizer" "jwt" {
  count = var.environment == "production" || var.jwt_issuer != "" ? 1 : 0

  api_id           = aws_apigatewayv2_api.notification.id
  authorizer_type  = "JWT"
  name             = "${var.name_prefix}-jwt-auth"
  identity_sources = ["$request.header.Authorization"]

  jwt_configuration {
    audience = [var.jwt_audience]
    issuer   = var.jwt_issuer
  }

  lifecycle {
    precondition {
      condition     = var.jwt_issuer != "" && var.jwt_audience != ""
      error_message = "Production Notification API requires non-empty jwt_issuer and jwt_audience."
    }
  }
}

resource "aws_lambda_permission" "apigw" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.notification.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.notification.execution_arn}/*/*"
}
