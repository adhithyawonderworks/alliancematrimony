(function () {
  var endpoint = 'https://dsvapacndcszdgmvyaub.supabase.co/functions/v1/website-statistics';

  function record(data) {
    data.path = window.location.pathname;
    fetch(endpoint, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(data),
      keepalive: true
    }).then(function (response) {
      if (!response.ok) throw new Error('Statistics service returned ' + response.status);
    }).catch(function (error) { console.error('Unable to record website activity:', error); });
  }

  window.trackMembershipSubmission = function (details) {
    record({
      action: 'membership_submission',
      name: details.firstname,
      email: details.email,
      phone: details.phone
    });
  };
  record({ action: 'visit' });
}());
