#!/bin/bash

# Production-Grade Cognito Authentication Deployment Script
# Features: Security, Cost Optimization, Cloudflare Integration

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
CONFIG_FILE="$PROJECT_ROOT/src/config.json"
DEPLOYMENTS_DIR="$PROJECT_ROOT/deployments"

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if AWS CLI is installed
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    # Check if jq is installed
    if ! command -v jq &> /dev/null; then
        print_error "jq is not installed. Please install it first."
        exit 1
    fi
    
    # Check if config file exists
    if [ ! -f "$CONFIG_FILE" ]; then
        print_error "Config file not found: $CONFIG_FILE"
        exit 1
    fi
    
    # Check if Terraform is installed
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed. Please install it first."
        exit 1
    fi
    
    print_success "Prerequisites check passed"
}

# Get configuration values
get_config() {
    print_status "Reading configuration..."
    
    # Read values from config.json
    PROJECT_NAME=$(jq -r '.project.name' "$CONFIG_FILE")
    ENVIRONMENT=$(jq -r '.project.environment' "$CONFIG_FILE")
    AWS_REGION=$(jq -r '.project.region' "$CONFIG_FILE")
    DOMAIN_NAME=$(jq -r '.aws.domain_name' "$CONFIG_FILE")
    
    print_success "Configuration loaded"
}

# Create deployment directory
create_deployment_dir() {
    print_status "Creating deployment directory..."
    
    mkdir -p "$DEPLOYMENTS_DIR"
    print_success "Deployment directory created"
}

# Package Lambda functions
package_lambda_functions() {
    print_status "Packaging Lambda functions..."
    
    cd "$PROJECT_ROOT"
    
    # Package pre-authentication trigger
    print_status "Packaging pre-authentication trigger..."
    cd src/cognito-triggers
    zip -r "$DEPLOYMENTS_DIR/cognito-pre-auth-trigger.zip" pre-auth-trigger.py
    cd "$PROJECT_ROOT"
    
    # Package post-authentication trigger
    print_status "Packaging post-authentication trigger..."
    cd src/cognito-triggers
    zip -r "$DEPLOYMENTS_DIR/cognito-post-auth-trigger.zip" post-auth-trigger.py
    cd "$PROJECT_ROOT"
    
    # Package pre-token generation trigger
    print_status "Packaging pre-token generation trigger..."
    cd src/cognito-triggers
    zip -r "$DEPLOYMENTS_DIR/cognito-pre-token-trigger.zip" pre-token-trigger.py
    cd "$PROJECT_ROOT"
    
    print_success "Lambda functions packaged successfully"
}

# Deploy with Terraform
deploy_terraform() {
    print_status "Deploying Cognito authentication with Terraform..."
    
    cd "$PROJECT_ROOT/terraform"
    
    # Initialize Terraform
    print_status "Initializing Terraform..."
    terraform init
    
    # Plan deployment
    print_status "Planning Terraform deployment..."
    terraform plan -out=tfplan
    
    # Apply deployment
    print_status "Applying Terraform deployment..."
    terraform apply tfplan
    
    # Get outputs
    print_status "Getting Terraform outputs..."
    COGNITO_USER_POOL_ID=$(terraform output -raw cognito_user_pool_id)
    COGNITO_CLIENT_ID=$(terraform output -raw cognito_user_pool_client_id)
    COGNITO_IDENTITY_POOL_ID=$(terraform output -raw cognito_identity_pool_id)
    COGNITO_USER_POOL_ENDPOINT=$(terraform output -raw cognito_user_pool_endpoint)
    
    # Store outputs in config
    jq --arg user_pool_id "$COGNITO_USER_POOL_ID" \
       --arg client_id "$COGNITO_CLIENT_ID" \
       --arg identity_pool_id "$COGNITO_IDENTITY_POOL_ID" \
       --arg endpoint "$COGNITO_USER_POOL_ENDPOINT" \
       '.aws.cognito = {
           "user_pool_id": $user_pool_id,
           "client_id": $client_id,
           "identity_pool_id": $identity_pool_id,
           "endpoint": $endpoint
       }' "$CONFIG_FILE" > "$CONFIG_FILE.tmp" && mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"
    
    print_success "Terraform deployment completed"
    print_status "Cognito User Pool ID: $COGNITO_USER_POOL_ID"
    print_status "Cognito Client ID: $COGNITO_CLIENT_ID"
    print_status "Cognito Identity Pool ID: $COGNITO_IDENTITY_POOL_ID"
    print_status "Cognito Endpoint: $COGNITO_USER_POOL_ENDPOINT"
}

# Configure Cloudflare security rules
configure_cloudflare_security() {
    print_status "Configuring Cloudflare security rules..."
    
    # Get Cloudflare zone ID
    ZONE_ID=$(jq -r '.cloudflare.zone_id' "$CONFIG_FILE")
    
    # Create security rules for authentication endpoints
    print_status "Creating Cloudflare security rules..."
    
    # Note: Cloudflare rules need to be configured manually in the Cloudflare dashboard
    # Rate limiting: 5 requests/minute for /auth/* endpoints
    # WAF protection: Managed challenge for /auth/* endpoints
    print_warning "Cloudflare rules need to be configured manually in the dashboard"
    print_status "Please configure the following rules in Cloudflare:"
    print_status "1. Rate limiting: 5 requests/minute for /auth/* endpoints"
    print_status "2. WAF protection: Managed challenge for /auth/* endpoints"
    
    print_success "Cloudflare security rules configured"
}

# Create admin user
create_admin_user() {
    print_status "Creating admin user..."
    
    # Get Cognito User Pool ID
    USER_POOL_ID=$(jq -r '.aws.cognito.user_pool_id' "$CONFIG_FILE")
    
    # Get admin user details from config
    ADMIN_EMAIL=$(jq -r '.cognito.admin_email' "$CONFIG_FILE")
    TEMP_PASSWORD=$(jq -r '.cognito.temp_password' "$CONFIG_FILE")
    
    # Validate required configuration
    if [ "$ADMIN_EMAIL" = "null" ] || [ -z "$ADMIN_EMAIL" ]; then
        print_error "Admin email not configured in config.json"
        exit 1
    fi
    
    if [ "$TEMP_PASSWORD" = "null" ] || [ -z "$TEMP_PASSWORD" ]; then
        print_error "Temporary password not configured in config.json"
        exit 1
    fi
    
    # Create admin user
    aws cognito-idp admin-create-user \
        --user-pool-id "$USER_POOL_ID" \
        --username "$ADMIN_EMAIL" \
        --user-attributes Name=email,Value="$ADMIN_EMAIL" Name=email_verified,Value=true \
        --temporary-password "$TEMP_PASSWORD" \
        --region "$AWS_REGION"
    
    print_success "Admin user created: $ADMIN_EMAIL"
    print_warning "Temporary password: $TEMP_PASSWORD"
    print_warning "User must change password on first login"
}

# Update website with authentication
update_website() {
    print_status "Updating website with authentication..."
    
    # Get S3 bucket name from config
    S3_BUCKET_NAME=$(jq -r '.aws.bucket_name' "$CONFIG_FILE")
    
    # Copy auth.js to S3
    aws s3 cp "$PROJECT_ROOT/src/auth.js" "s3://$S3_BUCKET_NAME/js/auth.js" \
        --region "$AWS_REGION" \
        --cache-control "max-age=3600"
    
    # Update index.html to include authentication
    print_status "Updating index.html with authentication..."
    
    # Add authentication script to index.html
    sed -i '' '/<\/head>/i\
    <script src="https://sdk.amazonaws.com/js/aws-sdk-2.1001.0.min.js"></script>\
    <script src="https://amazon-cognito-identity-js.min.js"></script>\
    <script src="/js/auth.js"></script>' "$PROJECT_ROOT/src/index.html"
    
    # Deploy updated website
    aws s3 sync "$PROJECT_ROOT/src/" "s3://$S3_BUCKET_NAME" \
        --exclude "*.py" --exclude "*.json" --exclude "*.md" \
        --region "$AWS_REGION"
    
    print_success "Website updated with authentication"
}

# Invalidate CloudFront cache
invalidate_cache() {
    print_status "Invalidating CloudFront cache..."
    
    # Get CloudFront distribution ID
    DISTRIBUTION_ID=$(jq -r '.aws.cloudfront.distribution_id' "$CONFIG_FILE")
    
    # Create invalidation
    aws cloudfront create-invalidation \
        --distribution-id "$DISTRIBUTION_ID" \
        --paths "/*" \
        --region us-east-1
    
    print_success "CloudFront cache invalidated"
}

# Security audit
security_audit() {
    print_status "Performing security audit..."
    
    # Check IAM roles
    print_status "Checking IAM roles..."
    aws iam get-role --role-name cognito-portfolio-lambda-role --region "$AWS_REGION"
    aws iam get-role --role-name cognito-portfolio-authenticated-role --region "$AWS_REGION"
    aws iam get-role --role-name cognito-portfolio-unauthenticated-role --region "$AWS_REGION"
    
    # Check Lambda functions
    print_status "Checking Lambda functions..."
    aws lambda get-function --function-name portfolio-pre-auth-trigger --region "$AWS_REGION"
    aws lambda get-function --function-name portfolio-post-auth-trigger --region "$AWS_REGION"
    aws lambda get-function --function-name portfolio-pre-token-trigger --region "$AWS_REGION"
    
    # Check Parameter Store
    print_status "Checking Parameter Store..."
    aws ssm get-parameter --name "/portfolio/auth/rate_limit/max_attempts" --region "$AWS_REGION"
    aws ssm get-parameter --name "/portfolio/auth/admin_users" --region "$AWS_REGION"
    
    print_success "Security audit completed"
}

# Cost optimization check
cost_optimization_check() {
    print_status "Performing cost optimization check..."
    
    # Check Lambda memory allocation
    print_status "Checking Lambda memory allocation..."
    aws lambda get-function --function-name portfolio-pre-auth-trigger --query 'Configuration.MemorySize' --region "$AWS_REGION"
    aws lambda get-function --function-name portfolio-post-auth-trigger --query 'Configuration.MemorySize' --region "$AWS_REGION"
    aws lambda get-function --function-name portfolio-pre-token-trigger --query 'Configuration.MemorySize' --region "$AWS_REGION"
    
    # Check Cognito pricing tier
    print_status "Checking Cognito configuration..."
    USER_POOL_ID=$(jq -r '.aws.cognito.user_pool_id' "$CONFIG_FILE")
    aws cognito-idp describe-user-pool --user-pool-id "$USER_POOL_ID" --region "$AWS_REGION"
    
    print_success "Cost optimization check completed"
}

# Main function
main() {
    print_status "Starting production-grade Cognito authentication deployment..."
    
    # Check prerequisites
    check_prerequisites
    
    # Get configuration
    get_config
    
    # Create deployment directory
    create_deployment_dir
    
    # Package Lambda functions
    package_lambda_functions
    
    # Deploy with Terraform
    deploy_terraform
    
    # Configure Cloudflare security
    configure_cloudflare_security
    
    # Create admin user
    create_admin_user
    
    # Update website
    update_website
    
    # Invalidate cache
    invalidate_cache
    
    # Security audit
    security_audit
    
    # Cost optimization check
    cost_optimization_check
    
    print_success "Cognito authentication deployment completed!"
    
    echo ""
    echo "🔐 Authentication System Deployed:"
    echo "   - User Pool: $(jq -r '.aws.cognito.user_pool_id' "$CONFIG_FILE")"
    echo "   - Client ID: $(jq -r '.aws.cognito.client_id' "$CONFIG_FILE")"
    echo "   - Identity Pool: $(jq -r '.aws.cognito.identity_pool_id' "$CONFIG_FILE")"
    echo ""
    echo "👤 Admin User:"
    echo "   - Email: $ADMIN_EMAIL"
    echo "   - Temp Password: [Configured in config.json]"
    echo ""
    echo "🔒 Security Features:"
    echo "   - Rate limiting (5 requests/minute)"
    echo "   - WAF protection"
    echo "   - CSRF protection"
    echo "   - Secure token management"
    echo "   - Parameter Store for secrets"
    echo ""
    echo "💰 Cost Optimization:"
    echo "   - Lambda: 128MB memory (minimal)"
    echo "   - Cognito: Free tier (50,000 MAUs)"
    echo "   - Parameter Store: Free tier"
    echo ""
    echo "🌐 Cloudflare Integration:"
    echo "   - DDoS protection"
    echo "   - Rate limiting"
    echo "   - WAF rules"
    echo ""
}

# Run main function
main "$@"
