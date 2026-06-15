# PowerShell Script: Cleanup Root Account Login Alert Resources
$REGION = "ap-southeast-1"
$ACCOUNT_ID = (aws sts get-caller-identity --query Account --output text)

Write-Host "=========================================="  -ForegroundColor Red
Write-Host "Cleanup: Root Account Login Alert" -ForegroundColor Red
Write-Host "=========================================="  -ForegroundColor Red
Write-Host ""

Write-Host "[1/7] Deleting CloudWatch Alarm..." -ForegroundColor Yellow
aws cloudwatch delete-alarms --alarm-names RootAccountLoginAlarm --region $REGION

Write-Host "[2/7] Deleting Metric Filter..." -ForegroundColor Yellow
aws logs delete-metric-filter `
  --log-group-name /aws/cloudtrail/root-account-logs `
  --filter-name RootAccountLoginFilter `
  --region $REGION

Write-Host "[3/7] Deleting SNS Topic..." -ForegroundColor Yellow
$TOPIC_ARN = "arn:aws:sns:${REGION}:${ACCOUNT_ID}:RootAccountLoginAlert"
aws sns delete-topic --topic-arn $TOPIC_ARN --region $REGION

Write-Host "[4/7] Deleting CloudWatch Log Group..." -ForegroundColor Yellow
aws logs delete-log-group --log-group-name /aws/cloudtrail/root-account-logs --region $REGION

Write-Host "[5/7] Deleting CloudTrail..." -ForegroundColor Yellow
aws cloudtrail delete-trail --name RootAccountMonitoring --region $REGION

Write-Host "[6/7] Checking S3 Bucket..." -ForegroundColor Yellow
$BUCKET = "root-account-cloudtrail-${ACCOUNT_ID}"
$bucketExists = aws s3 ls s3://$BUCKET 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "Emptying S3 bucket: $BUCKET" -ForegroundColor Gray
    aws s3 rm s3://$BUCKET --recursive
    Write-Host "Deleting S3 bucket: $BUCKET" -ForegroundColor Gray
    aws s3 rb s3://$BUCKET
} else {
    Write-Host "S3 bucket not found or already deleted" -ForegroundColor Gray
}

Write-Host "[7/7] Deleting IAM Role..." -ForegroundColor Yellow
aws iam delete-role-policy `
  --role-name CloudTrailToCloudWatchRole `
  --policy-name CloudTrailCloudWatchPolicy

aws iam delete-role --role-name CloudTrailToCloudWatchRole

Write-Host ""
Write-Host "=========================================="  -ForegroundColor Green
Write-Host "CLEANUP COMPLETE!" -ForegroundColor Green
Write-Host "=========================================="  -ForegroundColor Green
Write-Host ""
Write-Host "All resources deleted. No ongoing costs." -ForegroundColor Cyan
Write-Host ""
