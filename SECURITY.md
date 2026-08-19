# Security policy

MoonIcal parses untrusted calendar files. The parser therefore exposes limits
for line length, line count, nesting depth, and property count. Recurrence
expansion also requires a query window and caps both periods and results.

Supported security fixes are released for the latest minor version. Please do
not publish denial-of-service inputs before a fix is available; report them to
the repository owner through GitHub's private vulnerability reporting feature.

Applications should choose limits appropriate for their workload and must not
disable all bounds when processing user-supplied calendars.
