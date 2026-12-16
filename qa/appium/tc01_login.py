from appium import webdriver
from appium.options.android import UiAutomator2Options
import time

options = UiAutomator2Options()
options.platform_name = "Android"
options.automation_name = "UiAutomator2"
options.device_name = "TECNO LJ8k"
options.app = r"C:\Users\Olyvian\Documents\UMKM_SIGHT\mobile\build\app\outputs\flutter-apk\app-debug.apk"
options.no_reset = True
options.new_command_timeout = 30

print("Connecting...")
driver = webdriver.Remote("http://127.0.0.1:4723", options=options)
print("Connected!")

time.sleep(15)
print("15s elapsed")

# Try to get page source with a timeout
import signal
try:
    source = driver.page_source
    print("Page source length:", len(source))
    print(source[:500])
except Exception as e:
    print(f"Error getting page source: {e}")

driver.quit()
print("Done")
