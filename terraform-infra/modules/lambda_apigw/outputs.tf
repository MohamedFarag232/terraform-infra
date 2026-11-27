output "api_gateway_endpoint" {
  description = "API Gateway endpoint URL."
  value       = aws_apigatewayv2_api.notification.api_endpoint
}

output "api_gateway_id" {
  description = "API Gateway ID."
  value       = aws_apigatewayv2_api.notification.id
}

output "lambda_function_name" {
  description = "Lambda function name."
  value       = aws_lambda_function.notification.function_name
}

output "lambda_function_arn" {
  description = "Lambda function ARN."
  value       = aws_lambda_function.notification.arn
}

output "lambda_log_group_name" {
  description = "Lambda CloudWatch log group name."
  value       = aws_cloudwatch_log_group.lambda.name
}

output "apigw_log_group_name" {
  description = "API Gateway CloudWatch log group name."
  value       = aws_cloudwatch_log_group.apigw.name
}
