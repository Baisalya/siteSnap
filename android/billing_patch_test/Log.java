// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in ../billing_patch/LICENSE.
// Upstream in_app_purchase_android 0.5.3 test fixture, with stack-trace support.

package android.util;

import java.io.PrintWriter;
import java.io.StringWriter;

public class Log {
  public static int d(String tag, String msg) {
    System.out.println("DEBUG: " + tag + ": " + msg);
    return 0;
  }

  public static int i(String tag, String msg) {
    System.out.println("INFO: " + tag + ": " + msg);
    return 0;
  }

  public static int w(String tag, String msg) {
    System.out.println("WARN: " + tag + ": " + msg);
    return 0;
  }

  public static int e(String tag, String msg) {
    System.out.println("ERROR: " + tag + ": " + msg);
    return 0;
  }

  public static String getStackTraceString(Throwable error) {
    if (error == null) return "";
    StringWriter writer = new StringWriter();
    error.printStackTrace(new PrintWriter(writer));
    return writer.toString();
  }
}
