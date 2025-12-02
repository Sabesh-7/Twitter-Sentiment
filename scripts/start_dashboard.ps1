# Quick Start Script for Twitter Sentiment Dashboard
# This script helps you start the dashboard quickly

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Twitter Sentiment Analysis Dashboard" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Check if Python is installed
try {
    $pythonVersion = python --version 2>&1
    Write-Host "✓ Python found: $pythonVersion" -ForegroundColor Green
} catch {
    Write-Host "✗ Python not found. Please install Python 3.8+" -ForegroundColor Red
    exit 1
}

# Check if required packages are installed
Write-Host ""
Write-Host "Checking dependencies..." -ForegroundColor Yellow

$missingPackages = @()
$packages = @("flask", "flask_cors", "pandas", "pyarrow")

foreach ($package in $packages) {
    $check = python -c "import $package" 2>&1
    if ($LASTEXITCODE -ne 0) {
        $missingPackages += $package
    }
}

if ($missingPackages.Count -gt 0) {
    Write-Host "✗ Missing packages: $($missingPackages -join ', ')" -ForegroundColor Red
    Write-Host ""
    $install = Read-Host "Install missing packages now? (Y/N)"
    if ($install -eq 'Y' -or $install -eq 'y') {
        Write-Host "Installing dependencies..." -ForegroundColor Yellow
        pip install -r requirements.txt
    } else {
        Write-Host "Please install dependencies manually: pip install -r requirements.txt" -ForegroundColor Red
        exit 1
    }
} else {
    Write-Host "✓ All dependencies installed" -ForegroundColor Green
}

# Check if sentiment_data directory exists
if (-not (Test-Path "sentiment_data")) {
    Write-Host ""
    Write-Host "⚠ sentiment_data directory not found" -ForegroundColor Yellow
    Write-Host "The dashboard will show no data until the Spark consumer creates it." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Choose Deployment Mode:" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "1. Quick Demo (Simulator + Dashboard only)" -ForegroundColor White
Write-Host "   - No Twitter API needed" -ForegroundColor Gray
Write-Host "   - Uses sample tweets" -ForegroundColor Gray
Write-Host "   - Best for testing" -ForegroundColor Gray
Write-Host ""
Write-Host "2. Full Pipeline (Docker + Kafka + Producer + Spark)" -ForegroundColor White
Write-Host "   - Requires Twitter API Bearer Token" -ForegroundColor Gray
Write-Host "   - Production-like setup" -ForegroundColor Gray
Write-Host "   - Real tweet streaming" -ForegroundColor Gray
Write-Host ""
Write-Host "3. Dashboard Only (View existing data)" -ForegroundColor White
Write-Host "   - Just start the dashboard" -ForegroundColor Gray
Write-Host "   - View already processed data" -ForegroundColor Gray
Write-Host ""

$choice = Read-Host "Enter your choice (1, 2, or 3)"

switch ($choice) {
    "1" {
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host "Starting Quick Demo Mode" -ForegroundColor Cyan
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "This will open 3 terminal windows:" -ForegroundColor Yellow
        Write-Host "  1. Tweet Simulator (port 9999)" -ForegroundColor White
        Write-Host "  2. Spark Consumer (socket mode)" -ForegroundColor White
        Write-Host "  3. Dashboard API (port 5000)" -ForegroundColor White
        Write-Host ""
        Write-Host "Press any key to continue..." -ForegroundColor Green
        $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")

        # Start simulator
        Write-Host ""
        Write-Host "Starting Tweet Simulator..." -ForegroundColor Yellow
        Start-Process powershell -ArgumentList "-NoExit", "-Command", "python simulate_tweets.py --host localhost --port 9999"
        Start-Sleep -Seconds 2

        # Start Spark Consumer in socket mode
        Write-Host "Starting Spark Consumer (socket mode)..." -ForegroundColor Yellow
        $env:CONSUMER_MODE = "socket"
        Start-Process powershell -ArgumentList "-NoExit", "-Command", "`$env:CONSUMER_MODE='socket'; spark-submit spark_sentiment_consumer.py"
        Start-Sleep -Seconds 3

        # Start Dashboard
        Write-Host "Starting Dashboard API..." -ForegroundColor Yellow
        Start-Process powershell -ArgumentList "-NoExit", "-Command", "python dashboard_api.py"
        Start-Sleep -Seconds 2

        Write-Host ""
        Write-Host "========================================" -ForegroundColor Green
        Write-Host "Dashboard Started Successfully!" -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Green
        Write-Host ""
        Write-Host "Open your browser and navigate to:" -ForegroundColor White
        Write-Host "  http://localhost:5000" -ForegroundColor Cyan -NoNewline
        Write-Host ""
        Write-Host ""
        Write-Host "Press any key to open the dashboard in your default browser..." -ForegroundColor Yellow
        $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
        Start-Process "http://localhost:5000"
    }
    
    "2" {
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host "Starting Full Pipeline Mode" -ForegroundColor Cyan
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host ""
        
        # Check for Twitter token
        if (-not $env:TWITTER_BEARER_TOKEN) {
            Write-Host "⚠ TWITTER_BEARER_TOKEN not set" -ForegroundColor Yellow
            Write-Host ""
            $token = Read-Host "Enter your Twitter Bearer Token (or press Enter to skip)"
            if ($token) {
                $env:TWITTER_BEARER_TOKEN = $token
            } else {
                Write-Host "✗ Twitter token required for full pipeline mode" -ForegroundColor Red
                exit 1
            }
        } else {
            Write-Host "✓ Twitter Bearer Token found" -ForegroundColor Green
        }

        # Check Docker
        Write-Host ""
        Write-Host "Checking Docker..." -ForegroundColor Yellow
        try {
            docker --version | Out-Null
            Write-Host "✓ Docker found" -ForegroundColor Green
        } catch {
            Write-Host "✗ Docker not found. Please install Docker Desktop" -ForegroundColor Red
            exit 1
        }

        Write-Host ""
        Write-Host "Starting Docker services..." -ForegroundColor Yellow
        docker-compose up -d

        Write-Host ""
        Write-Host "Waiting for Kafka to be ready..." -ForegroundColor Yellow
        Start-Sleep -Seconds 10

        # Create Kafka topic
        Write-Host "Creating Kafka topic..." -ForegroundColor Yellow
        $kafkaContainer = docker ps --filter "ancestor=confluentinc/cp-kafka:latest" --format "{{.ID}}"
        if ($kafkaContainer) {
            docker exec -it $kafkaContainer bash -c "kafka-topics.sh --create --topic twitter-stream --bootstrap-server localhost:9092 --partitions 1 --replication-factor 1" 2>$null
            Write-Host "✓ Kafka topic created" -ForegroundColor Green
        } else {
            Write-Host "⚠ Kafka container not found, topic may already exist" -ForegroundColor Yellow
        }

        # Start components
        Write-Host ""
        Write-Host "Starting Twitter Producer..." -ForegroundColor Yellow
        Start-Process powershell -ArgumentList "-NoExit", "-Command", "`$env:TWITTER_BEARER_TOKEN='$env:TWITTER_BEARER_TOKEN'; python twitter_producer.py"
        Start-Sleep -Seconds 2

        Write-Host "Starting Spark Consumer..." -ForegroundColor Yellow
        Start-Process powershell -ArgumentList "-NoExit", "-Command", "spark-submit --packages org.apache.spark:spark-sql-kafka-0-10_2.12:3.5.0 spark_sentiment_consumer.py"
        Start-Sleep -Seconds 3

        Write-Host "Starting Dashboard API..." -ForegroundColor Yellow
        Start-Process powershell -ArgumentList "-NoExit", "-Command", "python dashboard_api.py"
        Start-Sleep -Seconds 2

        Write-Host ""
        Write-Host "========================================" -ForegroundColor Green
        Write-Host "Full Pipeline Started!" -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Green
        Write-Host ""
        Write-Host "Dashboard: http://localhost:5000" -ForegroundColor Cyan
        Write-Host "Spark UI: http://localhost:4040" -ForegroundColor Cyan
        Write-Host ""
        Start-Process "http://localhost:5000"
    }
    
    "3" {
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host "Starting Dashboard Only" -ForegroundColor Cyan
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host ""
        
        if (-not (Test-Path "sentiment_data")) {
            Write-Host "⚠ No sentiment_data directory found" -ForegroundColor Yellow
            Write-Host "The dashboard will show empty until data is available" -ForegroundColor Yellow
            Write-Host ""
        }

        Write-Host "Starting Dashboard API..." -ForegroundColor Yellow
        Start-Process powershell -ArgumentList "-NoExit", "-Command", "python dashboard_api.py"
        Start-Sleep -Seconds 2

        Write-Host ""
        Write-Host "========================================" -ForegroundColor Green
        Write-Host "Dashboard Started!" -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Green
        Write-Host ""
        Write-Host "Open your browser and navigate to:" -ForegroundColor White
        Write-Host "  http://localhost:5000" -ForegroundColor Cyan
        Write-Host ""
        Start-Sleep -Seconds 2
        Start-Process "http://localhost:5000"
    }
    
    default {
        Write-Host "Invalid choice. Exiting..." -ForegroundColor Red
        exit 1
    }
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Useful Commands:" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Stop Docker services: docker-compose down" -ForegroundColor White
Write-Host "View logs: docker-compose logs -f" -ForegroundColor White
Write-Host "Check API health: curl http://localhost:5000/api/health" -ForegroundColor White
Write-Host ""
Write-Host "See FRONTEND_GUIDE.md for more information" -ForegroundColor Gray
Write-Host ""
