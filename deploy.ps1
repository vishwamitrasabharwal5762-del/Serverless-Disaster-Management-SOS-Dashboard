$ErrorActionPreference = "Stop"
$REGION = "ap-south-1"
$STACK_NAME = "resq-cloud"
$ALERT_EMAIL = "vishwamitrasabharwal5762@gmail.com"
$timestamp = [int][double]::Parse((Get-Date -UFormat %s))
$S3_BUCKET = "$STACK_NAME-deploy-$timestamp"
$tmpDir = "$env:TEMP\lambda-pkg-$timestamp"
$aws = "C:\Program Files\Amazon\AWSCLIV2\aws.exe"

Write-Host "ResQ Cloud Deployment Starting..." -ForegroundColor Green
Write-Host "Creating S3 bucket..." -ForegroundColor Cyan
& $aws s3 mb "s3://$S3_BUCKET" --region $REGION

Write-Host "Packaging Lambda functions..." -ForegroundColor Cyan
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
Copy-Item "sos_handler.py" "$tmpDir\"
Copy-Item "get_alerts.py" "$tmpDir\"

Push-Location $tmpDir
Compress-Archive -Path "sos_handler.py" -DestinationPath "sos_handler.zip" -Force
& $aws s3 cp "sos_handler.zip" "s3://$S3_BUCKET/sos_handler.zip"
Compress-Archive -Path "get_alerts.py" -DestinationPath "get_alerts.zip" -Force
& $aws s3 cp "get_alerts.zip" "s3://$S3_BUCKET/get_alerts.zip"
Pop-Location

Write-Host "Deploying CloudFormation stack..." -ForegroundColor Cyan
& $aws cloudformation deploy --template-file "cloudformation.yaml" --stack-name $STACK_NAME --parameter-overrides AlertEmail=$ALERT_EMAIL ProjectName=$STACK_NAME --capabilities CAPABILITY_NAMED_IAM --region $REGION

Write-Host "Updating Lambda functions..." -ForegroundColor Cyan
& $aws lambda update-function-code --function-name "$STACK_NAME-sos-handler" --s3-bucket $S3_BUCKET --s3-key sos_handler.zip --region $REGION
& $aws lambda update-function-code --function-name "$STACK_NAME-get-alerts" --s3-bucket $S3_BUCKET --s3-key get_alerts.zip --region $REGION

Write-Host "Fetching API URL..." -ForegroundColor Cyan
$output = & $aws cloudformation describe-stacks --stack-name $STACK_NAME --region $REGION --query "Stacks[0].Outputs[?OutputKey=='ApiUrl'].OutputValue" --output text
$API_URL = $output.Trim()

Write-Host "DEPLOYMENT COMPLETE!" -ForegroundColor Green
Write-Host "API URL: $API_URL" -ForegroundColor Yellow

Write-Host "Patching index.html..." -ForegroundColor Cyan
$content = Get-Content "index.html" -Raw
$content = $content -replace "YOUR_API_GATEWAY_URL", $API_URL
Set-Content "index.html" $content

Remove-Item $tmpDir -Recurse -Force
Write-Host "Done! Check your email for SNS confirmation." -ForegroundColor Green

