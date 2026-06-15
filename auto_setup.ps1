# PowerShell Script: Auto Setup Root Account Login Alert
# Region
$REGION = "ap-southeast-1"
$LOG_GROUP = "/aws/cloudtrail/root-account-logs"
$ACCOUNT_ID = (aws sts get-caller-identity --query Account --output text)

Write-Host "=========================================="  -ForegroundColor Cyan
Write-Host "AWS Root Account Login Alert Setup" -ForegroundColor Cyan
Write-Host "=========================================="  -ForegroundColor Cyan
Write-Host ""

# Get user email
$EMAIL = Read-Host "Enter your email for alerts"

Write-Host "`n[Step 1/7] Creating CloudWatch Log Group..." -ForegroundColor Yellow
aws logs create-log-group --log-group-name $LOG_GROUP --region $REGION
if ($LASTEXITCODE -ne 0) {
    Write-Host "Log group may already exist, continuing..." -ForegroundColor Gray
}

Write-Host "`n[Step 2/7] Creating IAM Role for CloudTrail..." -ForegroundColor Yellow

# Trust policy
@"
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {"Service": "cloudtrail.amazonaws.com"},
    "Action": "sts:AssumeRole"
  }]
}
"@ | Out-File -FilePath "cloudtrail-trust-policy.json" -Encoding utf8

aws iam create-role `
  --role-name CloudTrailToCloudWatchRole `
  --assume-role-policy-document file://cloudtrail-trust-policy.json

# Permissions policy
@"
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Action": ["logs:CreateLogStream", "logs:PutLogEvents"],
    "Resource": "arn:aws:logs:${REGION}:*:log-group:${LOG_GROUP}:*"
  }]
}
"@ | Out-File -FilePath "cloudtrail-policy.json" -Encoding utf8

aws iam put-role-policy `
  --role-name CloudTrailToCloudWatchRole `
  --policy-name CloudTrailCloudWatchPolicy `
  --policy-document file://cloudtrail-policy.json

Write-Host "`n[Step 3/7] Waiting for IAM role to propagate (15 seconds)..." -ForegroundColor Yellow
Start-Sleep -Seconds 15

Write-Host "`n[Step 4/7] Creating Metric Filter..." -ForegroundColor Yellow
aws logs put-metric-filter `
  --log-group-name $LOG_GROUP `
  --filter-name RootAccountLoginFilter `
  --filter-pattern '{ $.userIdentity.type = "Root" && $.eventType != "AwsServiceEvent" }' `
  --metric-transformations metricName=RootAccountLoginCount,metricNamespace=Security,metricValue=1 `
  --region $REGION

Write-Host "`n[Step 5/7] Creating SNS Topic..." -ForegroundColor Yellow
$TOPIC_ARN = (aws sns create-topic --name RootAccountLoginAlert --region $REGION --query 'TopicArn' --output text)
Write-Host "Topic ARN: $TOPIC_ARN" -ForegroundColor Green

Write-Host "`n[Step 6/7] Subscribing email to SNS..." -ForegroundColor Yellow
aws sns subscribe `
  --topic-arn $TOPIC_ARN `
  --protocol email `
  --notification-endpoint $EMAIL `
  --region $REGION

Write-Host "`nIMPORTANT: Check your email ($EMAIL) and CONFIRM the subscription!" -ForegroundColor Red
Write-Host "Press Enter after confirming..." -ForegroundColor Yellow
Read-Host

Write-Host "`n[Step 7/7] Creating CloudWatch Alarm..." -ForegroundColor Yellow
aws cloudwatch put-metric-alarm `
  --alarm-name RootAccountLoginAlarm `
  --alarm-description "Alert when root account is used to login" `
  --metric-name RootAccountLoginCount `
  --namespace Security `
  --statistic Sum `
  --period 300 `
  --threshold 1 `
  --comparison-operator GreaterThanOrEqualToThreshold `
  --evaluation-periods 1 `
  --alarm-actions $TOPIC_ARN `
  --treat-missing-data notBreaching `
  --region $REGION

Write-Host "`n=========================================="  -ForegroundColor Green
Write-Host "SETUP COMPLETE!"  -ForegroundColor Green
Write-Host "=========================================="  -ForegroundColor Green
Write-Host ""
Write-Host "Resources created:" -ForegroundColor Cyan
Write-Host "1. CloudWatch Log Group: $LOG_GROUP"
Write-Host "2. IAM Role: CloudTrailToCloudWatchRole"
Write-Host "3. Metric Filter: RootAccountLoginFilter"
Write-Host "4. SNS Topic: $TOPIC_ARN"
Write-Host "5. CloudWatch Alarm: RootAccountLoginAlarm"
Write-Host ""
Write-Host "NEXT STEPS:" -ForegroundColor Yellow
Write-Host "1. Go to CloudTrail console and enable trail (or use AWS CLI)"
Write-Host "2. Login with ROOT account to test"
Write-Host "3. Wait 5-10 minutes for alert email"
Write-Host ""
Write-Host "CloudTrail Console: https://console.aws.amazon.com/cloudtrail" -ForegroundColor Cyan
Write-Host ""
