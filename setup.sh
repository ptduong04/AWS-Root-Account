#!/bin/bash
# Lab: Alert on AWS Root Account Login
# Security monitoring for root account access

REGION="ap-southeast-1"
TRAIL_NAME="RootAccountMonitoring"
LOG_GROUP_NAME="/aws/cloudtrail/root-account-logs"
S3_BUCKET="root-account-cloudtrail-$(aws sts get-caller-identity --query Account --output text)"
SNS_TOPIC_NAME="RootAccountLoginAlert"
ALARM_NAME="RootAccountLoginAlarm"

echo "=========================================="
echo "Step 1: Enable CloudTrail"
echo "=========================================="

# Create S3 bucket for CloudTrail
echo "Creating S3 bucket: $S3_BUCKET"
aws s3 mb s3://$S3_BUCKET --region $REGION

# Create bucket policy for CloudTrail
cat > /tmp/bucket-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AWSCloudTrailAclCheck",
      "Effect": "Allow",
      "Principal": {
        "Service": "cloudtrail.amazonaws.com"
      },
      "Action": "s3:GetBucketAcl",
      "Resource": "arn:aws:s3:::$S3_BUCKET"
    },
    {
      "Sid": "AWSCloudTrailWrite",
      "Effect": "Allow",
      "Principal": {
        "Service": "cloudtrail.amazonaws.com"
      },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::$S3_BUCKET/AWSLogs/*",
      "Condition": {
        "StringEquals": {
          "s3:x-amz-acl": "bucket-owner-full-control"
        }
      }
    }
  ]
}
EOF

aws s3api put-bucket-policy --bucket $S3_BUCKET --policy file:///tmp/bucket-policy.json

# Create CloudWatch Log Group
echo "Creating CloudWatch Log Group: $LOG_GROUP_NAME"
aws logs create-log-group --log-group-name $LOG_GROUP_NAME --region $REGION

# Create IAM role for CloudTrail to write to CloudWatch
echo "Creating IAM role for CloudTrail..."
cat > /tmp/cloudtrail-trust-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "cloudtrail.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF

aws iam create-role \
  --role-name CloudTrailToCloudWatchRole \
  --assume-role-policy-document file:///tmp/cloudtrail-trust-policy.json

# Attach inline policy to role
cat > /tmp/cloudtrail-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "arn:aws:logs:$REGION:*:log-group:$LOG_GROUP_NAME:*"
    }
  ]
}
EOF

aws iam put-role-policy \
  --role-name CloudTrailToCloudWatchRole \
  --policy-name CloudTrailCloudWatchPolicy \
  --policy-document file:///tmp/cloudtrail-policy.json

# Get role ARN
ROLE_ARN=$(aws iam get-role --role-name CloudTrailToCloudWatchRole --query 'Role.Arn' --output text)

echo "Waiting 10 seconds for IAM role to propagate..."
sleep 10

# Create CloudTrail
echo "Creating CloudTrail: $TRAIL_NAME"
aws cloudtrail create-trail \
  --name $TRAIL_NAME \
  --s3-bucket-name $S3_BUCKET \
  --include-global-service-events \
  --is-multi-region-trail \
  --enable-log-file-validation \
  --cloud-watch-logs-log-group-arn "arn:aws:logs:$REGION:$(aws sts get-caller-identity --query Account --output text):log-group:$LOG_GROUP_NAME:*" \
  --cloud-watch-logs-role-arn $ROLE_ARN \
  --region $REGION

# Start logging
aws cloudtrail start-logging --name $TRAIL_NAME --region $REGION

echo "CloudTrail enabled and logging to CloudWatch!"

echo ""
echo "=========================================="
echo "Step 2: Create Metric Filter"
echo "=========================================="

# Create metric filter for Root Account Login
aws logs put-metric-filter \
  --log-group-name $LOG_GROUP_NAME \
  --filter-name RootAccountLoginFilter \
  --filter-pattern '{ $.userIdentity.type = "Root" && $.eventType != "AwsServiceEvent" }' \
  --metric-transformations \
    metricName=RootAccountLoginCount,\
metricNamespace=Security,\
metricValue=1 \
  --region $REGION

echo "Metric filter created!"

echo ""
echo "=========================================="
echo "Step 3: Create SNS Topic"
echo "=========================================="

# Create SNS topic
TOPIC_ARN=$(aws sns create-topic --name $SNS_TOPIC_NAME --region $REGION --query 'TopicArn' --output text)

echo "SNS Topic created: $TOPIC_ARN"
echo "Enter your email for alerts:"
read EMAIL

# Subscribe email
aws sns subscribe \
  --topic-arn $TOPIC_ARN \
  --protocol email \
  --notification-endpoint $EMAIL \
  --region $REGION

echo "Email subscription created. Please check your email and CONFIRM the subscription!"
echo "Press Enter after confirming..."
read

echo ""
echo "=========================================="
echo "Step 4: Create CloudWatch Alarm"
echo "=========================================="

# Create alarm
aws cloudwatch put-metric-alarm \
  --alarm-name $ALARM_NAME \
  --alarm-description "Alert when root account is used to login" \
  --metric-name RootAccountLoginCount \
  --namespace Security \
  --statistic Sum \
  --period 300 \
  --threshold 1 \
  --comparison-operator GreaterThanOrEqualToThreshold \
  --evaluation-periods 1 \
  --alarm-actions $TOPIC_ARN \
  --treat-missing-data notBreaching \
  --region $REGION

echo "CloudWatch Alarm created!"

echo ""
echo "=========================================="
echo "SETUP COMPLETE!"
echo "=========================================="
echo ""
echo "Resources created:"
echo "1. CloudTrail: $TRAIL_NAME"
echo "2. S3 Bucket: $S3_BUCKET"
echo "3. CloudWatch Log Group: $LOG_GROUP_NAME"
echo "4. Metric Filter: RootAccountLoginFilter"
echo "5. SNS Topic: $TOPIC_ARN"
echo "6. CloudWatch Alarm: $ALARM_NAME"
echo ""
echo "To test: Login to AWS Console using ROOT account"
echo "Wait 5-10 minutes for alarm to trigger"
echo ""
