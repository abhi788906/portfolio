#!/bin/bash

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

# Load configuration from config.json
load_config() {
    print_status "Loading configuration from $CONFIG_FILE..."
    
    if [ ! -f "$CONFIG_FILE" ]; then
        print_error "Config file not found: $CONFIG_FILE"
        exit 1
    fi
    
    # Load configuration using jq
    DOMAIN_NAME=$(jq -r '.aws.domain_name' "$CONFIG_FILE")
    AWS_REGION=$(jq -r '.project.region' "$CONFIG_FILE")
    BILLING_API_ENDPOINT=$(jq -r '.aws.billing_api.function_name' "$CONFIG_FILE")
    
    # Validate required configuration
    if [ "$DOMAIN_NAME" = "null" ] || [ -z "$DOMAIN_NAME" ]; then
        print_error "Invalid domain name in config.json"
        exit 1
    fi
    
    if [ "$AWS_REGION" = "null" ] || [ -z "$AWS_REGION" ]; then
        print_error "Invalid AWS region in config.json"
        exit 1
    fi
    
    print_success "Configuration loaded successfully"
    print_status "Domain: $DOMAIN_NAME"
    print_status "AWS Region: $AWS_REGION"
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
    
    print_success "Prerequisites check passed"
}

# Get CloudFront distribution ID
get_distribution_id() {
    print_status "Getting CloudFront distribution ID..."
    
    # Try to get from Terraform output first
    cd "$PROJECT_ROOT/terraform"
    DISTRIBUTION_ID=$(terraform output -raw cloudfront_distribution_id 2>/dev/null)
    
    if [ -z "$DISTRIBUTION_ID" ]; then
        print_warning "Could not get distribution ID from Terraform, trying AWS CLI..."
        
        # Get distribution ID from AWS CLI using domain from config
        DISTRIBUTION_ID=$(aws cloudfront list-distributions \
            --query "DistributionList.Items[?Aliases.Items[?contains(@, '$DOMAIN_NAME')]].Id" \
            --output text \
            --region "$AWS_REGION")
    fi
    
    if [ -z "$DISTRIBUTION_ID" ]; then
        print_error "Could not find CloudFront distribution for $DOMAIN_NAME"
        exit 1
    fi
    
    print_success "Found CloudFront distribution: $DISTRIBUTION_ID"
    echo "$DISTRIBUTION_ID"
}

# Invalidate CDN cache
invalidate_cache() {
    local distribution_id="$1"
    local paths="${2:-/*}"
    
    print_status "Creating CloudFront invalidation..."
    print_status "Distribution ID: $distribution_id"
    print_status "Paths to invalidate: $paths"
    
    # Create invalidation (CloudFront operations must be in us-east-1)
    INVALIDATION_RESPONSE=$(aws cloudfront create-invalidation \
        --distribution-id "$distribution_id" \
        --paths "$paths" \
        --region us-east-1 2>&1)
    
    if [ $? -eq 0 ]; then
        INVALIDATION_ID=$(echo "$INVALIDATION_RESPONSE" | jq -r '.Invalidation.Id')
        print_success "Invalidation created successfully!"
        print_status "Invalidation ID: $INVALIDATION_ID"
        
        # Wait for invalidation to complete
        wait_for_invalidation "$distribution_id" "$INVALIDATION_ID"
    else
        print_error "Failed to create invalidation:"
        echo "$INVALIDATION_RESPONSE"
        exit 1
    fi
}

# Wait for invalidation to complete
wait_for_invalidation() {
    local distribution_id="$1"
    local invalidation_id="$2"
    
    print_status "Waiting for invalidation to complete..."
    
    while true; do
        STATUS=$(aws cloudfront get-invalidation \
            --distribution-id "$distribution_id" \
            --id "$invalidation_id" \
            --query 'Invalidation.Status' \
            --output text \
            --region us-east-1 2>/dev/null)
        
        case $STATUS in
            "InProgress")
                print_status "Invalidation in progress... (Status: $STATUS)"
                sleep 10
                ;;
            "Completed")
                print_success "Invalidation completed successfully!"
                break
                ;;
            *)
                print_warning "Unknown invalidation status: $STATUS"
                break
                ;;
        esac
    done
}

# Main function
main() {
    print_status "Starting CDN cache invalidation..."
    
    # Load configuration
    load_config
    
    # Check prerequisites
    check_prerequisites
    
    # Get distribution ID
    DISTRIBUTION_ID=$(get_distribution_id)
    
    # Invalidate cache
    invalidate_cache "$DISTRIBUTION_ID" "/*"
    
    print_success "CDN cache invalidation completed!"
    
    echo ""
    echo "🌐 Your website should now show the latest content:"
    echo "   https://$DOMAIN_NAME"
    echo ""
    
    # Show billing API endpoint if available
    if [ -n "$BILLING_API_ENDPOINT" ] && [ "$BILLING_API_ENDPOINT" != "null" ]; then
        echo "📊 Billing API endpoint:"
        echo "   https://$BILLING_API_ENDPOINT.$AWS_REGION.amazonaws.com/prod/billing"
        echo ""
    fi
}

# Run main function
main "$@"
