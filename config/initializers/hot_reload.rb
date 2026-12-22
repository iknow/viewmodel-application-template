# frozen_string_literal: true

# Rails only checks if we need to hot reload when a request is received and is
# not gated by a mutex. If multiple requests are received after a change is
# made, they all see the need to reload and will try to perform the reload.
#
# This adds a lock in front that ensures only one request will perform the
# reload and all other requests will wait for the reload to complete before
# executing.
module ActiveSupportReloaderLock
  @@mutex = Thread::Mutex.new
  @@cv = Thread::ConditionVariable.new
  @@reloading = false

  def run!(reset: false)
    should_reload = false
    if check!
      should_reload = @@mutex.synchronize do
        if @@reloading
          # Rails::Application::Finisher defines an InterlockHook that's added
          # to the default executor that takes a read lock when executing. So
          # at this point, we should have a read lock on dependencies.
          #
          # A read lock prevents a reloader on a separate thread from taking a
          # write lock so we have to temporarily yield the read lock so it
          # doesn't block the actual reloader thread.
          #
          # We can't put this lock in the InterlockHook as it also affects
          # GoodJob which does not run the reloader hooks.
          ActiveSupport::Dependencies.interlock.done_running
          @@cv.wait(@@mutex)
          ActiveSupport::Dependencies.interlock.start_running
          false
        else
          @@reloading = true
          true
        end
      end
    end

    # the super call can potentially reload if code was changed while we were
    # reloading, but we want to skip doing that for the requests that were
    # waiting on the previous reload since we want all reloads to go via our
    # lock
    if should_reload
      super
    else
      ActiveSupport::Reloader::Null
    end
  end

  def reloaded!
    super
  ensure
    @@mutex.synchronize do
      @@reloading = false
      @@cv.broadcast
    end
  end
end

module ActiveSupport
  class Reloader
    class << self
      prepend ActiveSupportReloaderLock
    end
  end
end
