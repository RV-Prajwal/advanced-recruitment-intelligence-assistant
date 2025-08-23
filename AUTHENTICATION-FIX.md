# 🔐 ARIA Authentication Fix for Interview Scheduling

## 🎯 Problem Identified

The error `Validation Error: recruiterId: Recruiter ID is required` occurs because:

1. **Session Service Issue**: The `getCurrentUser()` method returns `null`
2. **Authentication State**: The recruiter is not properly logged in
3. **Token Missing**: The `auth_token` is not present in localStorage
4. **ID Parsing**: `parseInt(undefined)` returns `NaN`, which becomes `null` in JSON

## 🔍 Error Location

File: `/frontend/src/app/pages/recruiter-dashboard/recruiter-dashboard.component.ts`
Line: 540
```typescript
const recruiterId = currentUser?.id ? parseInt(currentUser.id) : 1;
// When currentUser is null, this becomes parseInt(undefined) = NaN
```

## ✅ IMMEDIATE SOLUTION

### **Step 1: Launch Chrome with SSL Bypass**
```bash
# This opens Chrome with SSL certificate bypass
./setup-ssl-trust.sh bypass
```

### **Step 2: Login as Recruiter**

In the opened Chrome window:
1. Navigate to `https://localhost:4200`
2. Click on "Login" 
3. Use these credentials:
   - **User ID**: `recruiter1`
   - **User Type**: `recruiter` (select from dropdown)
4. Click "Login"

### **Step 3: Verify Authentication**

Open browser console (F12) and run:
```javascript
// Check if authenticated
localStorage.getItem('aria_session')

// Should return something like:
// {"token":"eyJ...", "userId":"recruiter1", "userType":"recruiter", ...}
```

### **Step 4: Try Interview Scheduling Again**

Now try scheduling an interview - the `recruiterId` should be properly populated.

## 🛠️ CODE FIX (If Manual Login Doesn't Work)

If the manual login approach doesn't work, here's a temporary code fix:

**Edit:** `/frontend/src/app/pages/recruiter-dashboard/recruiter-dashboard.component.ts`

**Find line ~540:**
```typescript
const recruiterId = currentUser?.id ? parseInt(currentUser.id) : 1;
```

**Replace with:**
```typescript
// Enhanced recruiter ID resolution with fallbacks
let recruiterId = 1; // Default fallback
if (currentUser?.id) {
  const parsedId = parseInt(currentUser.id);
  recruiterId = isNaN(parsedId) ? 1 : parsedId;
} else {
  // Try to get from session storage or other sources
  const sessionData = localStorage.getItem('aria_session');
  if (sessionData) {
    try {
      const session = JSON.parse(sessionData);
      if (session.userId) {
        const parsedId = parseInt(session.userId);
        recruiterId = isNaN(parsedId) ? 1 : parsedId;
      }
    } catch (e) {
      console.warn('Could not parse session data:', e);
    }
  }
}
```

**Find line ~541:**
```typescript
const recruiterName = currentUser?.name || 'Hiring Manager';
```

**Replace with:**
```typescript
// Enhanced recruiter name resolution
let recruiterName = 'Hiring Manager'; // Default
if (currentUser?.name) {
  recruiterName = currentUser.name;
} else {
  // Try to get from session
  const sessionData = localStorage.getItem('aria_session');
  if (sessionData) {
    try {
      const session = JSON.parse(sessionData);
      recruiterName = session.candidateName || session.recruiterName || 'Hiring Manager';
    } catch (e) {
      console.warn('Could not extract name from session:', e);
    }
  }
}
```

## 🧪 Test the Fix

After applying either solution:

1. **Check authentication status:**
   ```bash
   ./debug-auth.sh
   ```

2. **Test interview scheduling:**
   - Select a candidate
   - Click "Schedule Interview"
   - Choose "Schedule Now" 
   - Should work without validation errors

## 🔧 Alternative Authentication Methods

### Method 1: Direct API Login
```javascript
// Run in browser console
fetch('https://localhost:8080/api/user/sessions/login', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json'
  },
  body: JSON.stringify({
    userId: 'recruiter1',
    userType: 'recruiter'
  })
})
.then(response => response.json())
.then(data => {
  localStorage.setItem('aria_session', JSON.stringify(data));
  localStorage.setItem('auth_token', data.token);
  location.reload();
});
```

### Method 2: Manual Token Storage
```javascript
// If you have a valid token, store it manually
const mockSession = {
  token: 'your-jwt-token-here',
  userId: 'recruiter1',
  userType: 'recruiter',
  tokenType: 'Bearer',
  expiresIn: 86400
};
localStorage.setItem('aria_session', JSON.stringify(mockSession));
localStorage.setItem('auth_token', mockSession.token);
```

## 🐛 Debug Information

**Check these in browser console:**
```javascript
// 1. Check current session
console.log('Session:', localStorage.getItem('aria_session'));

// 2. Check auth token  
console.log('Auth Token:', localStorage.getItem('auth_token'));

// 3. Test session validation
fetch('/api/user/sessions/validate', {
  headers: {
    'Authorization': 'Bearer ' + localStorage.getItem('auth_token')
  }
}).then(r => r.json()).then(console.log);

// 4. Check current user from service
// (Run in Angular component context)
console.log('Current User:', this.sessionService.getCurrentUser());
```

## 🚨 If Nothing Works

**Last Resort - Hardcode Values:**

Edit `/frontend/src/app/pages/recruiter-dashboard/recruiter-dashboard.component.ts` line ~558:

```typescript
const scheduleRequest: InterviewScheduleRequest = {
  candidateId: parseInt(this.selectedCandidateForInterview.id?.toString() || '0'),
  candidateName: candidateName,
  candidateEmail: candidateEmail,
  recruiterId: 1, // HARDCODED - Replace with actual ID
  recruiterName: 'Test Recruiter', // HARDCODED
  recruiterEmail: 'recruiter@aria.com', // HARDCODED
  // ... rest of the fields
};
```

This will bypass the authentication issue temporarily while you fix the underlying session management.

## ✅ Success Indicators

You'll know it's fixed when:
1. ✅ No more "recruiterId: Recruiter ID is required" errors
2. ✅ Interview scheduling completes successfully
3. ✅ You see the green "Interview scheduled successfully" notification
4. ✅ Meeting links are generated and shared

## 📧 Next Steps After Fix

Once authentication is working:
1. Test the full interview flow end-to-end
2. Use the SSL bypass Chrome for candidate access
3. Verify meeting links work properly
4. Test the candidate interview room functionality
