import { useEffect, useState } from "react";

interface GoogleProfile {
  name: string;
  email: string;
  picture: string | null;
}

/**
 * Fetches the Google profile picture for the connected account.
 * Uses the server's calendar status endpoint which already has the OAuth token.
 * Falls back gracefully if the profile photo isn't available.
 */
export function useGoogleProfile(email: string | null): GoogleProfile | null {
  const [profile, setProfile] = useState<GoogleProfile | null>(null);

  useEffect(() => {
    if (!email) {
      setProfile(null);
      return;
    }

    // Try to fetch profile info from our server
    async function fetchProfile() {
      try {
        const res = await fetch("http://127.0.0.1:7331/calendar/profile");
        if (res.ok) {
          const data = await res.json();
          setProfile({
            name: data.name || email!.split("@")[0],
            email: email!,
            picture: data.picture || null,
          });
          return;
        }
      } catch {
        // Server might not have this endpoint yet
      }

      // Fallback: use Gravatar-style URL or just initials
      setProfile({
        name: email!.split("@")[0],
        email: email!,
        picture: null,
      });
    }

    fetchProfile();
  }, [email]);

  return profile;
}
