"""
Test script to verify the dashboard API endpoints are working correctly.
Run this after starting dashboard_api.py to check connectivity.

Usage:
    python test_dashboard.py
"""

import requests
import sys
import time
from colorama import init, Fore, Style

# Initialize colorama for colored output
try:
    init()
except:
    pass

API_BASE = "http://localhost:5000"

def print_header(text):
    print(f"\n{Fore.CYAN}{'='*60}{Style.RESET_ALL}")
    print(f"{Fore.CYAN}{text:^60}{Style.RESET_ALL}")
    print(f"{Fore.CYAN}{'='*60}{Style.RESET_ALL}\n")

def print_success(text):
    print(f"{Fore.GREEN}✓ {text}{Style.RESET_ALL}")

def print_error(text):
    print(f"{Fore.RED}✗ {text}{Style.RESET_ALL}")

def print_warning(text):
    print(f"{Fore.YELLOW}⚠ {text}{Style.RESET_ALL}")

def print_info(text):
    print(f"{Fore.BLUE}ℹ {text}{Style.RESET_ALL}")

def test_health():
    """Test health check endpoint"""
    print_header("Testing Health Check Endpoint")
    try:
        response = requests.get(f"{API_BASE}/api/health", timeout=5)
        if response.status_code == 200:
            data = response.json()
            print_success("Health check passed")
            print_info(f"Status: {data.get('status')}")
            print_info(f"Data path: {data.get('data_path')}")
            print_info(f"Data path exists: {data.get('data_path_exists')}")
            print_info(f"Parquet files: {data.get('parquet_files_count')}")
            return True
        else:
            print_error(f"Health check failed with status {response.status_code}")
            return False
    except requests.exceptions.ConnectionError:
        print_error("Cannot connect to API. Is dashboard_api.py running?")
        print_info("Start it with: python dashboard_api.py")
        return False
    except Exception as e:
        print_error(f"Health check failed: {e}")
        return False

def test_metrics():
    """Test metrics endpoint"""
    print_header("Testing Metrics Endpoint")
    try:
        response = requests.get(f"{API_BASE}/api/metrics", timeout=5)
        if response.status_code == 200:
            data = response.json()
            print_success("Metrics endpoint working")
            print_info(f"Total tweets: {data.get('total_tweets')}")
            print_info(f"Avg polarity: {data.get('avg_polarity'):.3f}")
            print_info(f"Avg subjectivity: {data.get('avg_subjectivity'):.3f}")
            print_info(f"Dominant sentiment: {data.get('dominant_sentiment')}")
            
            dist = data.get('sentiment_distribution', {})
            print_info(f"Positive: {dist.get('Positive', 0)}")
            print_info(f"Neutral: {dist.get('Neutral', 0)}")
            print_info(f"Negative: {dist.get('Negative', 0)}")
            
            if data.get('total_tweets') == 0:
                print_warning("No tweets in database yet")
                print_info("Start the Spark consumer to process tweets")
            
            return True
        else:
            print_error(f"Metrics endpoint failed with status {response.status_code}")
            return False
    except Exception as e:
        print_error(f"Metrics test failed: {e}")
        return False

def test_tweets():
    """Test tweets endpoint"""
    print_header("Testing Tweets Endpoint")
    try:
        response = requests.get(f"{API_BASE}/api/tweets", timeout=5)
        if response.status_code == 200:
            tweets = response.json()
            print_success("Tweets endpoint working")
            print_info(f"Retrieved {len(tweets)} tweets")
            
            if len(tweets) > 0:
                print_info("\nSample tweet:")
                tweet = tweets[0]
                print(f"  Text: {tweet.get('text', '')[:50]}...")
                print(f"  Sentiment: {tweet.get('sentiment')}")
                print(f"  Polarity: {tweet.get('polarity'):.3f}")
                print(f"  Subjectivity: {tweet.get('subjectivity'):.3f}")
            else:
                print_warning("No tweets available yet")
                print_info("Start the producer and Spark consumer to generate data")
            
            return True
        else:
            print_error(f"Tweets endpoint failed with status {response.status_code}")
            return False
    except Exception as e:
        print_error(f"Tweets test failed: {e}")
        return False

def test_dashboard_page():
    """Test dashboard HTML page"""
    print_header("Testing Dashboard Page")
    try:
        response = requests.get(f"{API_BASE}/", timeout=5)
        if response.status_code == 200 and 'html' in response.headers.get('content-type', ''):
            print_success("Dashboard page is accessible")
            print_info(f"Page size: {len(response.content)} bytes")
            return True
        else:
            print_error("Dashboard page not found or invalid")
            return False
    except Exception as e:
        print_error(f"Dashboard page test failed: {e}")
        return False

def test_response_time():
    """Test API response time"""
    print_header("Testing Response Time")
    try:
        start = time.time()
        response = requests.get(f"{API_BASE}/api/health", timeout=5)
        elapsed = (time.time() - start) * 1000
        
        if response.status_code == 200:
            print_success(f"Response time: {elapsed:.2f}ms")
            if elapsed < 100:
                print_info("Excellent response time")
            elif elapsed < 500:
                print_info("Good response time")
            else:
                print_warning("Slow response time, check system resources")
            return True
        else:
            print_error("Response time test failed")
            return False
    except Exception as e:
        print_error(f"Response time test failed: {e}")
        return False

def main():
    """Run all tests"""
    print(f"\n{Fore.CYAN}{'='*60}{Style.RESET_ALL}")
    print(f"{Fore.CYAN}{'Twitter Sentiment Dashboard Test Suite':^60}{Style.RESET_ALL}")
    print(f"{Fore.CYAN}{'='*60}{Style.RESET_ALL}")
    
    print_info(f"Testing API at: {API_BASE}")
    print_info(f"Timestamp: {time.strftime('%Y-%m-%d %H:%M:%S')}\n")
    
    results = {
        "Health Check": test_health(),
        "Dashboard Page": test_dashboard_page(),
        "Metrics Endpoint": test_metrics(),
        "Tweets Endpoint": test_tweets(),
        "Response Time": test_response_time()
    }
    
    # Summary
    print_header("Test Summary")
    
    passed = sum(results.values())
    total = len(results)
    
    for test_name, result in results.items():
        if result:
            print_success(f"{test_name}")
        else:
            print_error(f"{test_name}")
    
    print(f"\n{Fore.CYAN}Results: {passed}/{total} tests passed{Style.RESET_ALL}")
    
    if passed == total:
        print_success("\n🎉 All tests passed! Dashboard is working correctly.")
        print_info("\nOpen your browser and navigate to:")
        print(f"{Fore.CYAN}    http://localhost:5000{Style.RESET_ALL}\n")
        return 0
    else:
        print_error("\n❌ Some tests failed. Check the errors above.")
        print_info("\nTroubleshooting:")
        print("  1. Ensure dashboard_api.py is running")
        print("  2. Check if port 5000 is available")
        print("  3. Verify all dependencies are installed")
        print("  4. Check sentiment_data directory exists\n")
        return 1

if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print_warning("\n\nTest interrupted by user")
        sys.exit(1)
