# EVIDENCE REPORT - Alert on AWS Root Account Login

**Student Name:** Phạm Tùng Dương 

**Student ID:** XB-DN26-105 

**Lab:** Security Monitoring - Root Account Alert

---

## LAB OBJECTIVE

Implement security monitoring to detect and alert when AWS root account is used for login.

---

## AWS RESOURCES

**Region:** ap-southeast-1  
**Account ID:** 507044084219

### CloudTrail
- **Trail Name:** RootAccountMonitoring
- **Logs:** CloudWatch Logs

### CloudWatch
- **Log Group:** /aws/cloudtrail/root-account-logs
- **Metric Filter:** RootAccountLoginFilter
- **Metric:** Security/RootAccountLoginCount
- **Alarm:** RootAccountLoginAlarm

### SNS
- **Topic:** RootAccountLoginAlert
- **Email:** ptduong214@gmail.com

---

## IMPLEMENTATION STEPS

### Step 1: Enable CloudTrail with CloudWatch Logs
Created CloudTrail trail that captures all AWS API events and delivers logs to CloudWatch Log Group for real-time monitoring.

### Step 2: Create Metric Filter
Filter Pattern: `{ $.userIdentity.type = "Root" && $.eventType != "AwsServiceEvent" }`

Extracts root account login events from CloudTrail logs and creates metric RootAccountLoginCount.

### Step 3: Create CloudWatch Alarm
Alarm triggers when RootAccountLoginCount >= 1 in any 5-minute period. Sends notification to SNS topic.

### Step 4: Configure SNS Email Notification
SNS topic delivers email alert to ptduong214@gmail.com when alarm triggers.

### Step 5: Test System
Logged in using root account. System successfully detected login and sent alert within 5 minutes.

---

## EVIDENCE SCREENSHOTS

### Screenshot 1: CloudTrail Enabled with CloudWatch Logs

CloudTrail trail RootAccountMonitoring with CloudWatch Logs integration enabled.

![CloudTrail](./asset/01_cloudtrail_enabled.png)

---

### Screenshot 2: Metric Filter Configuration

Metric filter RootAccountLoginFilter extracting root account login events.

![Metric Filter](./asset/02_metric_filter.png)

---

### Screenshot 3: SNS Email Subscription Confirmed

Email subscription confirmed for SNS topic RootAccountLoginAlert.

![SNS Confirmed](./asset/03_sns_confirmed.png)

---

### Screenshot 4: CloudWatch Alarm Created

CloudWatch alarm monitoring RootAccountLoginCount metric.

![Alarm Created](./asset/04_alarm_created.png)

---

### Screenshot 5: Root Account Login

AWS Console logged in using root account for testing.

![Root Login](./asset/05_root_login.png)

---

### Screenshot 6: Email Alert Received

Email alert received when root account login detected.

![Email Alert](./asset/06_email_alert.png)

---

### Screenshot 7: Alarm State ALARM

CloudWatch alarm in ALARM state after detecting root login.

![Alarm State](./asset/07_alarm_state.png)

---

## TEST RESULTS

### Root Login Detection
System successfully detected root account login within 5 minutes of console access.

### Metric Collection
CloudTrail logs delivered to CloudWatch. Metric filter extracted 90 root account events.

### Alarm Trigger
Alarm transitioned from "Insufficient data" to "ALARM" state when metric threshold exceeded.

### Email Notification
Alert email delivered to ptduong214@gmail.com confirming SNS integration.

---

## SECURITY IMPACT

### Why Root Account Monitoring Matters

Root account has unrestricted access to all AWS resources. If compromised:
- Attacker can delete all resources
- Access all data including sensitive information
- Modify billing and close account
- Create backdoor access via new IAM users

### This Solution Provides

1. Real-time detection of root account usage
2. Immediate email notification to security team
3. Audit trail of all root account activities
4. Compliance with security best practices






